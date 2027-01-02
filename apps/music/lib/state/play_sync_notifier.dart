// Copyright 2026 NEETROF
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:uuid/uuid.dart';

import '../services/connectivity_service.dart';
import '../services/play_sync_service.dart';
import 'music_data_epoch.dart';
import 'music_data_erasure.dart';
import 'play_outbox_store.dart';
import 'play_reward_cue.dart';
import 'play_session_envelope.dart';
import 'practice_places.dart';
import 'session_notifier.dart';
import 'session_summary.dart';
import 'streak_notifier.dart';

part 'play_sync_notifier.g.dart';

const _uuid = Uuid();

/// Exponential backoff (with full jitter) between failed outbox drains (change:
/// add-play-activity-profile). `attempt` starts at 1; the delay doubles each
/// attempt from 1s, capped at 5 minutes, then a uniform jitter in `[0, delay]` is
/// applied so many clients don't retry in lockstep. Pure + injectable RNG so it
/// is unit-testable.
Duration playOutboxBackoff(int attempt, {Random? random}) {
  final rng = random ?? Random();
  const baseMs = 1000;
  const capMs = 5 * 60 * 1000;
  final exp = (baseMs * pow(2, (attempt - 1).clamp(0, 20))).toInt();
  final capped = exp.clamp(baseMs, capMs);
  return Duration(milliseconds: (capped * rng.nextDouble()).toInt());
}

/// Seam for scheduling a delayed retry of a failed drain. Behind a provider so
/// tests can install a no-op scheduler and drive drains deterministically (no
/// real timers firing mid-test).
abstract class PlayRetryScheduler {
  void schedule(Duration delay, void Function() action);
  void cancel();
}

/// Production [PlayRetryScheduler] over a single reschedulable [Timer].
class TimerRetryScheduler implements PlayRetryScheduler {
  Timer? _timer;

  @override
  void schedule(Duration delay, void Function() action) {
    _timer?.cancel();
    _timer = Timer(delay, action);
  }

  @override
  void cancel() => _timer?.cancel();
}

@Riverpod(keepAlive: true)
PlayRetryScheduler playRetryScheduler(Ref ref) {
  final scheduler = TimerRetryScheduler();
  ref.onDispose(scheduler.cancel);
  return scheduler;
}

/// Reliable, no-loss delivery of end-of-session play stats (change: add-play-
/// activity-profile, D1/D2). Captures each session into the durable
/// [PlayOutboxStore] **before** any network attempt, then drains the outbox:
/// each entry is removed **only** on the server's persisted-ack; on failure it is
/// kept and retried with exponential backoff. Delivery is per-user (each entry is
/// sent only while its producing account is the signed-in one) and resumes on
/// **app launch**, **regained connectivity**, and **(re)authentication**.
///
/// The notifier state is the number of pending (un-acked) entries — a small
/// signal the UI can surface ("syncing…") and tests can assert against.
@Riverpod(keepAlive: true)
class PlaySyncNotifier extends _$PlaySyncNotifier {
  int _attempt = 0;
  // Serializes drains so concurrent triggers (launch, capture, connectivity)
  // never overlap and `await drain()` always includes the caller's own work.
  Future<void> _chain = Future<void>.value();
  // The drain that waits its turn, if any: it will read whatever is added until then,
  // so a network that comes and goes does not queue one each time.
  Future<void>? _queued;
  // Set once the container is gone (app shutdown). Every entry point checks it,
  // so an in-flight or scheduled drain never reads a disposed container — the
  // pending entries are durable and flush on the next launch anyway.
  bool _disposed = false;

  PlayOutboxStore get _store => ref.read(playOutboxStoreProvider);
  PlaySyncService get _service => ref.read(playSyncServiceProvider);

  /// The plays of the player signed in that the server does not have.
  Future<int> _pending() async {
    final entries = await _store.all();
    if (_disposed) return 0;
    final userId = ref.read(currentUserIdProvider);
    return entries.where((e) => e.userId == userId).length;
  }

  @override
  int build() {
    // Resume on (re)authentication: when an online session appears, flush.
    ref.listen(canUseOnlineServicesProvider, (_, online) {
      if (online) unawaited(drain());
    });
    // The plays of another player wait for them.
    ref.listen(currentUserIdProvider, (_, _) async {
      final pending = await _pending();
      if (!_disposed) state = pending;
    });
    // This device was emptied: so was the outbox (change: add-music-data-erasure).
    ref.listen(musicDataEpochProvider, (_, _) async {
      final pending = await _pending();
      if (!_disposed) state = pending;
    });
    // Resume on regained connectivity.
    final sub = ref.watch(connectivityServiceProvider).onOnline.listen((_) {
      unawaited(drain());
    });
    ref.onDispose(() {
      _disposed = true;
      sub.cancel();
    });
    // Resume on app launch — after build returns (never touch state early).
    Future.microtask(() async {
      if (_disposed) return;
      state = await _pending();
      await drain();
    });
    return 0;
  }

  /// Capture a completed session durably (before any network attempt), then try
  /// to deliver. Safe offline — the entry persists and a later drain sends it.
  /// A session produced with no signed-in account is not captured (it could not
  /// be attributed/delivered); the local session summary still records it.
  ///
  /// [run] is what it counts for its piece (change: add-music-practice-places).
  Future<void> captureSession(SessionResult result, {RunCount? run}) async {
    if (_disposed) return;
    final userId = ref.read(currentUserIdProvider);
    if (userId == null) return;
    // Stamp the real wall-clock time AT capture (session end). `result.playedAtMs`
    // is the scorer's monotonic clock (ms since the run started, for reaction
    // timing) — NOT an epoch — so it must not drive the heatmap's day bucketing.
    final now = DateTime.now();
    final envelope = PlaySessionEnvelope(
      sessionId: run?.id ?? _uuid.v7(),
      userId: userId,
      scoreId: result.pieceId.isEmpty ? null : result.pieceId,
      playedAtMs: await ref.read(musicDataErasureProvider.notifier).stamp(now),
      tzOffsetMinutes: now.timeZoneOffset.inMinutes,
      overallSyncPct: result.overallSyncPct,
      sessionResultJson: jsonEncode(result.toJson()),
      run: run,
    );
    // Arm the reward cue for THIS run before any delivery, so the summary that is
    // about to open shows what this session earned and never a previous one's
    // number (change: add-play-rewards).
    ref.read(playRewardCueProvider.notifier).arm(envelope.sessionId);
    await _store.add(envelope);
    state = await _pending();
    await drain();
  }

  /// Capture a completed **practice** session durably (change: add-measure-range-
  /// practice, D4): a scoreless activity record — session id, score, timestamp —
  /// carrying no sync%/`SessionResult`, written to the same durable outbox before
  /// any network attempt and delivered through `recordPractice`.
  ///
  /// The caller records **once per practice session** (not per loop lap), so
  /// looping never inflates the day's practice count; server-side de-duplication
  /// by the session id makes a retried delivery a no-op on top of that. A
  /// practice produced with no signed-in account is not captured (it could not be
  /// attributed), exactly like a scored session.
  ///
  /// [run] is given for a run finished with part of the kit muted: its score is
  /// kept for the piece alone.
  Future<void> capturePractice({String? scoreId, RunCount? run}) async {
    if (_disposed) return;
    final userId = ref.read(currentUserIdProvider);
    if (userId == null) return;
    final now = DateTime.now();
    final envelope = PlaySessionEnvelope(
      sessionId: run?.id ?? _uuid.v7(),
      userId: userId,
      scoreId: (scoreId == null || scoreId.isEmpty) ? null : scoreId,
      playedAtMs: await ref.read(musicDataErasureProvider.notifier).stamp(now),
      tzOffsetMinutes: now.timeZoneOffset.inMinutes,
      // No grade: practice is activity, never a score.
      overallSyncPct: 0,
      sessionResultJson: '',
      isPractice: true,
      run: run,
    );
    await _store.add(envelope);
    state = await _pending();
    await drain();
  }

  /// Deliver every pending entry for the signed-in user, removing each **only**
  /// on the server's ack. On the first failure the remaining entries are kept and
  /// a backoff retry is scheduled — nothing un-acked is ever dropped. Drains are
  /// serialized, so `await drain()` waits for any in-flight drain then its own.
  Future<void> drain() {
    if (_queued case final queued?) return queued;
    final next = _chain.then((_) {
      _queued = null;
      return _drainOnce();
    });
    _queued = next;
    // Keep the chain alive even if a drain throws unexpectedly.
    _chain = next.catchError((_) {});
    return next;
  }

  Future<void> _drainOnce() async {
    if (_disposed) return;
    final userId = ref.read(currentUserIdProvider);
    // Not authenticated (or account unresolved): entries wait for sign-in.
    if (userId == null || !ref.read(canUseOnlineServicesProvider)) return;
    try {
      if (!(await _store.all()).any((e) => e.userId == userId)) return;
      // Nothing from before an erasure goes up (change: add-music-data-erasure).
      final erasure = ref.read(musicDataErasureProvider.notifier);
      if (!await erasure.ensureFresh()) return _scheduleRetry();
      // Read after the check, which may have emptied it.
      final entries = await _store.all();
      var deliveredActivity = false;
      for (final e in entries) {
        // Per-user delivery: never send another account's session.
        if (e.userId != userId) continue;
        try {
          // A practice entry goes to the scoreless ingest; a scored session to
          // the scored one. Same ack/retry contract either way.
          final awarded = e.isPractice
              ? await _service.recordPractice(e)
              : await _service.recordSession(e);
          // The ack carries what the run earned (change: add-play-rewards);
          // publish it for the summary. Ignored unless this is the armed run, so
          // a backlog draining after a spell offline never mislabels the cue.
          ref.read(playRewardCueProvider.notifier).report(e.sessionId, awarded);
          // Either kind advances the practice streak server-side (change:
          // add-practice-streak): the streak counts days at the keyboard, and a
          // drilled passage is one as fully as a scored run.
          deliveredActivity = true;
          // Persisted-ack received → safe to drop the entry.
          await _store.remove(e.sessionId);
        } catch (_) {
          // Keep this and every remaining entry; retry with backoff.
          _scheduleRetry();
          return;
        }
      }
      _attempt = 0; // a clean pass resets the backoff
      if (deliveredActivity) {
        // Signal that the server has seen today's activity, so anything derived
        // from it (the practice streak) can refresh ITSELF. A bump, not a
        // reach-in: this notifier does not know what listens.
        ref.read(streakRevisionProvider.notifier).bump();
      }
    } finally {
      if (!_disposed) state = await _pending();
    }
  }

  void _scheduleRetry() {
    _attempt++;
    ref
        .read(playRetrySchedulerProvider)
        .schedule(playOutboxBackoff(_attempt), () => unawaited(drain()));
  }
}
