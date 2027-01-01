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
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show setEquals;
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/connectivity_service.dart';
import '../services/course_catalog_service.dart';
import '../services/preferences_service.dart';
import 'music_data_epoch.dart';
import 'music_data_erasure.dart';
import 'session_notifier.dart';
import 'session_state.dart';
import 'sync_retry.dart';

part 'course_completion_notifier.freezed.dart';
part 'course_completion_notifier.g.dart';

/// Which courses the user has completed (change: add-notation-courses).
///
/// This is the **local** source of truth (persisted in `shared_preferences`),
/// which the cross-device sync (tranche 5) will reconcile with the server on top
/// of. [loaded] is false until the persisted set arrives, so a tile never flashes
/// "not completed" for a returning user.
@freezed
sealed class CourseCompletionState with _$CourseCompletionState {
  const CourseCompletionState._();

  const factory CourseCompletionState({
    @Default(false) bool loaded,
    @Default(<String>{}) Set<String> completed,

    /// Courses whose piece step was passed at least once (change:
    /// add-music-piece-lessons). A course can be passed without being
    /// completed (the learner left after the run) and completed without
    /// being passed (visited).
    @Default(<String>{}) Set<String> passed,

    /// Best overall synchronisation reached on each course's piece steps.
    /// Monotonic: a later, lower run never lowers it.
    @Default(<String, double>{}) Map<String, double> bestPct,

    /// Best score of each piece step, by [pieceStepKey], on this device only:
    /// a lesson may play several pieces, and the server keeps one best for the
    /// whole lesson.
    @Default(<String, double>{}) Map<String, double> stepBest,

    /// The lessons the server does not have as they are here.
    @Default(<String>{}) Set<String> unsent,
  }) = _CourseCompletionState;

  /// Whether course [id] is marked completed.
  bool isCompleted(String id) => completed.contains(id);

  /// Whether a piece step of course [id] was ever passed.
  bool isPassed(String id) => passed.contains(id);

  /// Completed, with a piece step run but never passed — the path's third
  /// state. Without any piece run the course is plainly completed.
  bool isVisited(String id) =>
      completed.contains(id) && bestPct.containsKey(id) && !passed.contains(id);

  /// Done for the "next lesson" choice: completed or passed.
  bool isDone(String id) => completed.contains(id) || passed.contains(id);
}

/// The key of one piece step: its course, and its index among the steps shown.
String pieceStepKey(String courseId, int stepIndex) => '$courseId#$stepIndex';

/// Owns the completed-course set: restores it, and marks a course completed once
/// (idempotent) when the lesson player reaches the end. Persistence goes through
/// the injectable [preferencesServiceProvider] seam, so it is unit-testable
/// without native storage.
@Riverpod(keepAlive: true)
class CourseCompletion extends _$CourseCompletion {
  static const String prefsKey = 'courses.completed.v1';
  static const String passedKey = 'courses.passed.v1';
  static const String bestKey = 'courses.best.v1';
  static const String stepBestKey = 'courses.stepbest.v1';
  static const String unsentKey = 'courses.unsent.v1';
  static const keys = [prefsKey, passedKey, bestKey, stepBestKey, unsentKey];

  /// Where [key] is kept for an account. Alone, it is that of nobody: a guest, or
  /// the app from before the lessons were kept by account.
  static String keyOf(String key, String? userId) =>
      userId == null ? key : '$key:$userId';

  /// The reconciliation waits for it: a result recorded on a previous launch is
  /// sent instead of being read as absent.
  late Future<void> _restoring;
  String? _userId;

  /// False once let go, until built again: an answer that comes then is dropped.
  bool _here = false;
  late SyncRetry _retry;
  StreamSubscription<void>? _online;

  @override
  CourseCompletionState build() {
    ref.watch(musicDataEpochProvider);
    // Who is there is not known yet: nothing is shown as not done.
    final userId = _userId = ref.watch(currentUserIdProvider);
    final starting =
        userId == null &&
        ref.watch(sessionNotifierProvider.select((s) => s is SessionUnknown));
    _restoring = starting ? Future.value() : _restore();
    _retry = SyncRetry(ref, _sync);
    _here = true;
    ref.onDispose(() {
      _here = false;
      _online?.cancel();
      _online = null;
    });
    if (userId != null) unawaited(_retry.ask());
    return const CourseCompletionState();
  }

  /// Reconciles with the cross-device server record: pulls the server's
  /// completed set into the local one, and pushes any local-only completions up
  /// (so a guest's completions land on their account after sign-in). Any failure
  /// leaves the local set untouched, and is tried again: later, and at the return of
  /// the network.
  Future<void> _sync() async {
    if (ref.read(currentUserIdProvider) == null) return;
    _online ??= ref
        .read(connectivityServiceProvider)
        .onOnline
        .listen((_) => unawaited(_retry.networkIsBack()));
    final retry = _retry;
    await _reconcile() ? retry.reset() : retry.failed();
  }

  /// Sends now what the server does not have; ends once it answered, or did not.
  Future<void> syncNow() => _retry.networkIsBack();

  Future<void> _setUnsent(Set<String> ids) async {
    if (setEquals(ids, state.unsent)) return;
    state = state.copyWith(unsent: ids);
    await _keep();
  }

  /// Not through [ref], which refuses between a change of account, or an erasure,
  /// and the next [build].
  T _read<T>(ProviderListenable<T> provider) => ref.container.read(provider);

  /// Whether nothing was forgotten since [epoch], with [userId] still there.
  bool _isNow(int epoch, String? userId) =>
      _here &&
      _read(musicDataEpochProvider.notifier).isNow(epoch) &&
      userId == _userId;

  /// False when the server is to be asked again.
  Future<bool> _reconcile() async {
    // Nothing from before an erasure goes up (change: add-music-data-erasure).
    final service = ref.read(courseProgressServiceProvider);
    final erasure = ref.read(musicDataErasureProvider.notifier);
    final userId = _userId;
    final epoch = ref.read(musicDataEpochProvider);
    await _restoring;
    if (!await erasure.ensureFresh()) {
      return ref.read(currentUserIdProvider) == null;
    }
    final knownErasedAt = await erasure.knownErasedAt();
    final List<CourseProgressRecord> records;
    try {
      records = await service.progress();
    } catch (_) {
      return false; // offline: local only for now
    }
    // Emptied meanwhile, or someone else is there: this is built again, and reconciles again.
    if (!_isNow(epoch, userId)) return true;
    final refused = <String>{};
    final server = {for (final r in records) r.courseId: r};
    state = state.copyWith(
      loaded: true,
      completed: {
        ...state.completed,
        for (final r in records)
          if (r.completed) r.courseId,
      },
      passed: {
        ...state.passed,
        for (final r in records)
          if (r.passed) r.courseId,
      },
      bestPct: _best(state.bestPct, {
        for (final r in records) r.courseId: ?r.bestSyncPct,
      }),
    );
    final local = state;
    for (final id in local.completed) {
      if (server[id]?.completed ?? false) continue;
      try {
        await service.recordCompletion(id, knownErasedAt: knownErasedAt);
      } catch (_) {
        refused.add(id);
      }
    }
    for (final MapEntry(key: id, value: best) in local.bestPct.entries) {
      final known = server[id];
      final passed = local.passed.contains(id);
      if (best <= (known?.bestSyncPct ?? -1) &&
          (!passed || (known?.passed ?? false))) {
        continue;
      }
      try {
        await service.recordPieceResult(
          id,
          passed: passed,
          syncPct: best,
          knownErasedAt: knownErasedAt,
        );
      } catch (_) {
        refused.add(id);
      }
    }
    if (!_isNow(epoch, userId)) return true;
    await _setUnsent({
      // Done meanwhile: each sends itself.
      for (final id in state.unsent)
        if (!local.isDone(id) && !local.bestPct.containsKey(id)) id,
      ...refused,
    });
    return refused.isEmpty;
  }

  /// The higher of the two for each key.
  static Map<String, double> _best(
    Map<String, double> a,
    Map<String, double> b,
  ) => {
    ...a,
    for (final MapEntry(:key, :value) in b.entries)
      key: math.max(value, a[key] ?? value),
  };

  Future<void> _restore() async {
    final prefs = ref.read(preferencesServiceProvider);
    final userId = _userId;
    final epoch = ref.read(musicDataEpochProvider);
    var stored = await _storedOf(prefs, userId);
    // Done by nobody yet: it belongs to whoever signs in, and the server may not
    // have it.
    final nobodys = userId == null
        ? const CourseCompletionState()
        : await _storedOf(prefs, null);
    final adopts = nobodys != const CourseCompletionState();
    if (!_isNow(epoch, userId)) return;
    if (adopts) {
      stored = _join(stored, nobodys).copyWith(
        unsent: {
          ...stored.unsent,
          ...nobodys.completed,
          ...nobodys.bestPct.keys,
        },
      );
    }
    // Union with anything already marked in memory: a completion recorded before
    // the restore finished (a race) must not be clobbered by the restored set.
    state = _join(stored, state).copyWith(loaded: true);
    if (!adopts) return;
    await _write(userId, state);
    for (final key in keys) {
      try {
        await prefs.remove(key);
      } catch (_) {}
    }
  }

  static CourseCompletionState _join(
    CourseCompletionState a,
    CourseCompletionState b,
  ) => CourseCompletionState(
    completed: {...a.completed, ...b.completed},
    passed: {...a.passed, ...b.passed},
    bestPct: _best(a.bestPct, b.bestPct),
    stepBest: _best(a.stepBest, b.stepBest),
    unsent: {...a.unsent, ...b.unsent},
  );

  static Future<CourseCompletionState> _storedOf(
    PreferencesService prefs,
    String? userId,
  ) async => CourseCompletionState(
    completed: await _ids(prefs, keyOf(prefsKey, userId)),
    passed: await _ids(prefs, keyOf(passedKey, userId)),
    bestPct: await _scores(prefs, keyOf(bestKey, userId)),
    stepBest: await _scores(prefs, keyOf(stepBestKey, userId)),
    unsent: await _ids(prefs, keyOf(unsentKey, userId)),
  );

  /// Keeps what is known, once what was kept before is part of it.
  Future<void> _keep() async {
    final userId = _userId;
    final epoch = _read(musicDataEpochProvider);
    await _restoring;
    if (_isNow(epoch, userId)) await _write(userId, state);
  }

  Future<void> _write(String? userId, CourseCompletionState s) async {
    for (final (key, value) in [
      (prefsKey, s.completed.toList()),
      (passedKey, s.passed.toList()),
      (bestKey, s.bestPct),
      (stepBestKey, s.stepBest),
      (unsentKey, s.unsent.toList()),
    ]) {
      await _store(keyOf(key, userId), value);
    }
  }

  /// What is stored under [key], or null: without storage nothing is falsely
  /// "completed", and the state is still marked loaded so the UI shows.
  static Future<Object?> _stored(PreferencesService prefs, String key) async {
    try {
      final raw = await prefs.getString(key);
      return raw == null ? null : jsonDecode(raw);
    } catch (_) {
      return null;
    }
  }

  static Future<Set<String>> _ids(PreferencesService prefs, String key) async =>
      switch (await _stored(prefs, key)) {
        final List<dynamic> ids => ids.whereType<String>().toSet(),
        _ => {},
      };

  static Future<Map<String, double>> _scores(
    PreferencesService prefs,
    String key,
  ) async => switch (await _stored(prefs, key)) {
    final Map<String, dynamic> scores => {
      for (final MapEntry(:key, :value) in scores.entries)
        if (value is num) key: value.toDouble(),
    },
    _ => {},
  };

  Future<void> _store(String key, Object value) async {
    try {
      await _read(preferencesServiceProvider).setString(key, jsonEncode(value));
    } catch (_) {}
  }

  /// Records on the server too, so it shows on the user's other devices. What it did
  /// not get goes with the next reconciliation.
  Future<void> _send(
    String id,
    Future<void> Function(CourseProgressService service, int knownErasedAt)
    call,
  ) async {
    final userId = _userId;
    if (userId == null) return;
    final epoch = _read(musicDataEpochProvider);
    await _setUnsent({...state.unsent, id});
    if (!_read(canUseOnlineServicesProvider)) return;
    try {
      final service = _read(courseProgressServiceProvider);
      final erasure = _read(musicDataErasureProvider.notifier);
      await call(service, await erasure.knownErasedAt());
      if (!_isNow(epoch, userId)) return;
      await _setUnsent({...state.unsent}..remove(id));
    } catch (_) {
      if (!_isNow(epoch, userId)) return;
      await _setUnsent({...state.unsent, id});
      _retry.failed();
    }
  }

  /// Records one run of the piece step [stepIndex] of course [id] (change:
  /// add-music-piece-lessons): a pass is kept, the best only rises. Reaching the
  /// end of the lesson is what completes it, not this.
  Future<void> recordPieceResult(
    String id, {
    required int stepIndex,
    required bool passed,
    required double syncPct,
  }) async {
    final before = state;
    state = before.copyWith(
      passed: {...before.passed, if (passed) id},
      bestPct: _best(before.bestPct, {id: syncPct}),
      stepBest: _best(before.stepBest, {pieceStepKey(id, stepIndex): syncPct}),
    );
    if (state == before) return;
    final now = state;
    await _keep();
    if (now.passed.length == before.passed.length &&
        now.bestPct[id] == before.bestPct[id]) {
      return;
    }
    await _send(
      id,
      (service, knownErasedAt) => service.recordPieceResult(
        id,
        passed: passed,
        syncPct: syncPct,
        knownErasedAt: knownErasedAt,
      ),
    );
  }

  /// Marks course [id] completed and persists the set. A no-op if already
  /// completed, so replays never churn storage.
  Future<void> markCompleted(String id) async {
    if (state.completed.contains(id)) return;
    final next = {...state.completed, id};
    state = state.copyWith(completed: next);
    await _keep();
    await _send(
      id,
      (service, knownErasedAt) =>
          service.recordCompletion(id, knownErasedAt: knownErasedAt),
    );
  }
}
