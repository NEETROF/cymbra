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

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/connectivity_service.dart';
import '../services/daily_session_service.dart';
import '../services/preferences_service.dart';
import 'daily_session_core.dart';
import 'music_data_epoch.dart';
import 'music_data_erasure.dart';
import 'now_provider.dart';
import 'session_notifier.dart';
import 'sync_retry.dart';

part 'today_ledger.freezed.dart';
part 'today_ledger.g.dart';

/// Where the days of [userId] are stored, or those of a guest when null.
String todayLedgerKey(String? userId) => 'daily_session:${userId ?? 'guest'}';

/// The day of the player. It only moves when told to: at midnight, or when the
/// app comes back.
@Riverpod(keepAlive: true)
class LocalDay extends _$LocalDay {
  @override
  String build() => localDayOf(ref.read(nowFnProvider)());

  void refresh() {
    final today = localDayOf(ref.read(nowFnProvider)());
    if (today != state) state = today;
  }
}

/// What was done today, and the goal of the day.
@freezed
abstract class TodayState with _$TodayState {
  const TodayState._();

  const factory TodayState({
    /// False until what the device kept is read.
    @Default(false) bool loaded,
    required String day,

    /// All that is known of today, and what the server does not have yet of the
    /// days before.
    @Default(<DoneActivity>[]) List<DoneActivity> known,
    @Default(<DoneActivity>[]) List<DoneActivity> unsent,

    /// Null while the player never chose.
    GoalChoice? goal,
    @Default(false) bool goalUnsent,

    /// Null while the player never said whether they play already.
    PathPlacement? placement,
    @Default(false) bool placementUnsent,

    /// Whether the server had its chance to say what the other devices know.
    @Default(false) bool settled,

    /// Seconds each piece was played on this device, on [practisedOn] only.
    @Default(<String, int>{}) Map<String, int> practised,
    @Default('') String practisedOn,
  }) = _TodayState;

  /// How long the piece [id] was played today on this device.
  Duration practiceOf(String id) =>
      Duration(seconds: practisedOn == day ? practised[id] ?? 0 : 0);

  /// Done today, earliest first.
  List<DoneActivity> get done => [
    for (final a in known)
      if (a.day == day) a,
  ];

  int get activities => goal?.activities ?? usualGoal;

  /// How many things the server does not have.
  int get unsentCount =>
      unsent.length + (goalUnsent ? 1 : 0) + (placementUnsent ? 1 : 0);
}

bool _isSame(DoneActivity a, DoneActivity b) =>
    a.kind == b.kind && a.id == b.id && a.day == b.day;

/// Both lists, each activity once at its earliest time, earliest first.
List<DoneActivity> _join(List<DoneActivity> a, List<DoneActivity> b) {
  final joined = [...a, ...b]..sort((x, y) => x.at.compareTo(y.at));
  return [
    for (final (i, x) in joined.indexed)
      if (!joined.take(i).any((y) => _isSame(x, y))) x,
  ];
}

/// Remembers what was done today and where the path starts, on this device and on the others of the account
/// (change: add-music-daily-session). One record per account, and one for a guest:
/// nothing passes from one to the other. It works offline; what the server does
/// not have waits here.
@Riverpod(keepAlive: true)
class TodayLedger extends _$TodayLedger {
  late Future<void> _restoring;
  late SyncRetry _retry;
  bool _syncing = false;
  bool _syncAgain = false;

  /// Changes when what is under way belongs to a former player.
  int _life = 0;

  @override
  TodayState build() {
    ref.watch(musicDataEpochProvider);
    ref.onDispose(() => _life++);
    _retry = SyncRetry(ref, sync);
    final userId = ref.watch(currentUserIdProvider);
    ref.listen(localDayProvider, (_, day) {
      state = state.copyWith(day: day);
      unawaited(sync());
    });
    if (userId != null) {
      final online = ref
          .watch(connectivityServiceProvider)
          .onOnline
          .listen((_) => unawaited(_retry.networkIsBack()));
      ref.onDispose(online.cancel);
    }
    _restoring = _restore(userId);
    unawaited(sync());
    return TodayState(day: ref.read(localDayProvider));
  }

  /// Lesson [id] was finished for the first time.
  Future<void> markLesson(String id) => _mark(ActivityKind.lesson, id);

  /// The piece in progress [id] was played to its end.
  Future<void> markPiece(String id) => _mark(ActivityKind.piece, id);

  /// The piece in progress [id] was played for [time] more. It is done once
  /// played for [enoughPractice] today, in one go or several.
  Future<void> practise(String id, Duration time) async {
    ref.read(localDayProvider.notifier).refresh();
    final day = state.day;
    if (state.done.any((a) => a.kind == ActivityKind.piece && a.id == id)) {
      return;
    }
    final total = state.practiceOf(id) + time;
    state = state.copyWith(
      practised: {
        if (state.practisedOn == day) ...state.practised,
        id: total.inSeconds,
      },
      practisedOn: day,
    );
    if (total >= enoughPractice) return markPiece(id);
    await _keep();
  }

  /// An exercise of lesson [id] was done again.
  Future<void> markReview(String id) => _mark(ActivityKind.review, id);

  Future<void> _mark(ActivityKind kind, String id) async {
    // The app may have stayed open past midnight.
    final now = ref.read(nowFnProvider)();
    final done = (
      kind: kind,
      id: id,
      day: localDayOf(now),
      at: now.millisecondsSinceEpoch,
    );
    if (state.known.any((a) => _isSame(a, done))) return;
    state = state.copyWith(
      known: _join(state.known, [done]),
      unsent: _join(state.unsent, [done]),
    );
    ref.read(localDayProvider.notifier).refresh();
    await _keep();
    await sync();
  }

  /// Makes a day of [activities], 1 to 3.
  Future<void> setGoal(int activities) async {
    assert(activities >= leastGoal && activities <= mostGoal);
    if (activities == state.activities) return;
    state = state.copyWith(
      goal: (activities: activities, changedAt: _after(state.goal?.changedAt)),
      goalUnsent: true,
    );
    await _keep();
    await sync();
  }

  /// Makes the path start at the lesson [id], or at the first one, without the
  /// placement test, when it is empty.
  Future<void> place(String id) async {
    state = state.copyWith(
      placement: (lessonId: id, placedAt: _after(state.placement?.placedAt)),
      placementUnsent: true,
    );
    await _keep();
    await sync();
  }

  /// Now, always later than the choice it replaces: the clock of the other device
  /// may be ahead.
  int _after(int? former) {
    final now = ref.read(nowFnProvider)().millisecondsSinceEpoch;
    return former == null || now > former ? now : former + 1;
  }

  /// Sends what the server does not have, and adds what the other devices did.
  /// Without an answer the device goes on alone, and asks again later.
  Future<void> sync() async {
    if (_syncing) {
      _syncAgain = true;
      return;
    }
    _syncing = true;
    try {
      do {
        _syncAgain = false;
        final life = _life;
        final answered = await _syncOnce();
        if (life == _life) answered ? _retry.reset() : _retry.failed();
        if (life == _life && !state.settled) {
          state = state.copyWith(settled: true);
        }
      } while (_syncAgain);
    } finally {
      _syncing = false;
    }
  }

  /// Sends now what the server does not have; ends once it answered, or did not.
  Future<void> syncNow() => _retry.networkIsBack();

  /// False when the server is to be asked again.
  Future<bool> _syncOnce() async {
    final userId = ref.read(currentUserIdProvider);
    if (userId == null) return true;
    final epochs = ref.read(musicDataEpochProvider.notifier);
    final epoch = ref.read(musicDataEpochProvider);
    final erasure = ref.read(musicDataErasureProvider.notifier);
    final service = ref.read(dailySessionServiceProvider);
    bool isCurrent() =>
        epochs.isNow(epoch) && ref.read(currentUserIdProvider) == userId;
    try {
      await _restoring;
      if (!await erasure.ensureFresh()) return !isCurrent();
      if (!isCurrent()) return true;
      // The server ignores what is dated before an erasure.
      final erasedAt = await erasure.knownErasedAt();
      int stamp(int at) => at > erasedAt ? at : erasedAt + 1;
      final before = state;
      final sent = before.unsent.reversed
          .take(DailySessionService.mostAtOnce)
          .toList();
      final goal = before.goalUnsent ? before.goal : null;
      final placement = before.placementUnsent ? before.placement : null;
      final record = await service.syncDay(
        day: before.day,
        done: [
          for (final a in sent)
            (kind: a.kind, id: a.id, day: a.day, at: stamp(a.at)),
        ],
        goal: goal == null
            ? null
            : (activities: goal.activities, changedAt: stamp(goal.changedAt)),
        placement: placement == null
            ? null
            : (
                lessonId: placement.lessonId,
                placedAt: stamp(placement.placedAt),
              ),
      );
      if (!isCurrent()) return true;
      final chosenMeanwhile = state.goal != before.goal;
      final placedMeanwhile = state.placement != before.placement;
      state = state.copyWith(
        known: _join(state.known, record.done),
        unsent: [
          for (final a in state.unsent)
            if (!sent.any((b) => _isSame(a, b))) a,
        ],
        goal: chosenMeanwhile ? state.goal : record.goal ?? state.goal,
        goalUnsent: chosenMeanwhile,
        placement: placedMeanwhile
            ? state.placement
            : record.placement ?? state.placement,
        placementUnsent:
            placedMeanwhile || (placement != null && record.placement == null),
      );
      await _keep();
      return true;
    } catch (e) {
      debugPrint('session of the day not synchronised ($e)');
      return false;
    }
  }

  Future<void> _restore(String? userId) async {
    final prefs = ref.read(preferencesServiceProvider);
    final epochs = ref.read(musicDataEpochProvider.notifier);
    final epoch = ref.read(musicDataEpochProvider);
    TodayState? stored;
    try {
      stored = _decode(await prefs.getString(todayLedgerKey(userId)));
    } catch (e) {
      debugPrint('session of the day not read ($e)');
    }
    if (!epochs.isNow(epoch) || ref.read(currentUserIdProvider) != userId) {
      return;
    }
    // Joined with what was done before the storage answered.
    state = state.copyWith(
      loaded: true,
      known: _join(stored?.known ?? const [], state.known),
      unsent: _join(stored?.unsent ?? const [], state.unsent),
      goal: state.goal ?? stored?.goal,
      goalUnsent: state.goalUnsent || (stored?.goalUnsent ?? false),
      placement: state.placement ?? stored?.placement,
      placementUnsent:
          state.placementUnsent || (stored?.placementUnsent ?? false),
      practised: {
        if (stored?.practisedOn == state.day) ...?stored?.practised,
        if (state.practisedOn == state.day) ...state.practised,
      },
      practisedOn: state.day,
    );
  }

  /// Keeps today, and what is still to send.
  Future<void> _keep() async {
    final userId = ref.read(currentUserIdProvider);
    final epochs = ref.read(musicDataEpochProvider.notifier);
    final epoch = ref.read(musicDataEpochProvider);
    try {
      await _restoring;
      if (!epochs.isNow(epoch) || ref.read(currentUserIdProvider) != userId) {
        return;
      }
      await ref
          .read(preferencesServiceProvider)
          .setString(todayLedgerKey(userId), _encode(state));
    } catch (e) {
      debugPrint('session of the day not kept ($e)');
    }
  }

  static String _encode(TodayState s) {
    List<Object> rows(List<DoneActivity> done) => [
      for (final a in done) [a.kind.name, a.id, a.day, a.at],
    ];
    return jsonEncode({
      'done': rows(s.done),
      'unsent': rows(s.unsent),
      if (s.goal case final goal?)
        'goal': [goal.activities, goal.changedAt, s.goalUnsent],
      if (s.placement case final placement?)
        'placement': [
          placement.lessonId,
          placement.placedAt,
          s.placementUnsent,
        ],
      if (s.practised.isNotEmpty) 'practised': [s.practisedOn, s.practised],
    });
  }

  /// How many things the server does not have in what is kept as [raw].
  static int unsentIn(String? raw) => _decode(raw)?.unsentCount ?? 0;

  static TodayState? _decode(String? raw) {
    if (raw == null) return null;
    final j = jsonDecode(raw) as Map<String, dynamic>;
    List<DoneActivity> rows(String key) => [
      for (final row in (j[key] as List?) ?? const [])
        if (row case [String kind, String id, String day, int at])
          (kind: ActivityKind.values.byName(kind), id: id, day: day, at: at),
    ];
    final goal = switch (j['goal']) {
      [int activities, int at, bool unsent] => (
        choice: (activities: activities, changedAt: at),
        unsent: unsent,
      ),
      _ => null,
    };
    final placement = switch (j['placement']) {
      [String id, int at, bool unsent] => (
        choice: (lessonId: id, placedAt: at),
        unsent: unsent,
      ),
      _ => null,
    };
    final practised = switch (j['practised']) {
      [String day, Map<String, dynamic> seconds] => (
        day: day,
        seconds: seconds.cast<String, int>(),
      ),
      _ => (day: '', seconds: const <String, int>{}),
    };
    return TodayState(
      day: '',
      known: rows('done'),
      unsent: rows('unsent'),
      goal: goal?.choice,
      goalUnsent: goal?.unsent ?? false,
      placement: placement?.choice,
      placementUnsent: placement?.unsent ?? false,
      practised: practised.seconds,
      practisedOn: practised.day,
    );
  }
}
