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
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/connectivity_service.dart';
import '../services/course_catalog_service.dart';
import '../services/preferences_service.dart';
import 'music_data_epoch.dart';
import 'music_data_erasure.dart';
import 'session_notifier.dart';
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

  /// The reconciliation waits for it: a result recorded on a previous launch is
  /// sent instead of being read as absent.
  late Future<void> _restoring;
  late SyncRetry _retry;
  StreamSubscription<void>? _online;

  @override
  CourseCompletionState build() {
    ref.watch(musicDataEpochProvider);
    _restoring = _restore();
    _retry = SyncRetry(ref, _sync);
    ref.onDispose(() {
      _online?.cancel();
      _online = null;
    });
    // Reconcile with the server as soon as the player is known (sign-in, or an
    // account resolved late), and once now if they already are.
    ref.listen(currentUserIdProvider, (_, userId) {
      if (userId != null) unawaited(_retry.ask());
    });
    if (ref.read(currentUserIdProvider) != null) unawaited(_retry.ask());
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
    await _store(unsentKey, ids.toList());
  }

  /// False when the server is to be asked again.
  Future<bool> _reconcile() async {
    // Nothing from before an erasure goes up (change: add-music-data-erasure).
    final service = ref.read(courseProgressServiceProvider);
    final erasure = ref.read(musicDataErasureProvider.notifier);
    final epochs = ref.read(musicDataEpochProvider.notifier);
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
    // Emptied meanwhile: this is built again, and reconciles again.
    if (!epochs.isNow(epoch)) return true;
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
    if (!epochs.isNow(epoch)) return true;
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
    final epochs = ref.read(musicDataEpochProvider.notifier);
    final epoch = ref.read(musicDataEpochProvider);
    final completed = await _ids(prefs, prefsKey);
    final passed = await _ids(prefs, passedKey);
    final best = await _scores(prefs, bestKey);
    final stepBest = await _scores(prefs, stepBestKey);
    final unsent = await _ids(prefs, unsentKey);
    if (!epochs.isNow(epoch)) return;
    // Union with anything already marked in memory: a completion recorded before
    // the restore finished (a race) must not be clobbered by the restored set.
    state = state.copyWith(
      loaded: true,
      completed: {...completed, ...state.completed},
      passed: {...passed, ...state.passed},
      bestPct: _best(best, state.bestPct),
      stepBest: _best(stepBest, state.stepBest),
      unsent: {...unsent, ...state.unsent},
    );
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
      await ref
          .read(preferencesServiceProvider)
          .setString(key, jsonEncode(value));
    } catch (_) {}
  }

  /// Records on the server too, so it shows on the user's other devices. What it did
  /// not get goes with the next reconciliation.
  Future<void> _send(
    String id,
    Future<void> Function(CourseProgressService service, int knownErasedAt)
    call,
  ) async {
    if (ref.read(currentUserIdProvider) == null) return;
    await _setUnsent({...state.unsent, id});
    if (!ref.read(canUseOnlineServicesProvider)) return;
    try {
      final service = ref.read(courseProgressServiceProvider);
      final erasure = ref.read(musicDataErasureProvider.notifier);
      await call(service, await erasure.knownErasedAt());
      await _setUnsent({...state.unsent}..remove(id));
    } catch (_) {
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
    await _store(passedKey, now.passed.toList());
    await _store(bestKey, now.bestPct);
    await _store(stepBestKey, now.stepBest);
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
    await _store(prefsKey, next.toList());
    await _send(
      id,
      (service, knownErasedAt) =>
          service.recordCompletion(id, knownErasedAt: knownErasedAt),
    );
  }
}
