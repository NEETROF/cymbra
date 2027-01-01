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

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/services/connectivity_service.dart';
import 'package:music/services/course_catalog_service.dart';
import 'package:music/services/music_data_service.dart';
import 'package:music/services/music_local_data.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/state/course_completion_notifier.dart';
import 'package:music/state/music_data_erasure.dart';
import 'package:music/state/session_notifier.dart';
import 'package:music/state/sync_retry.dart';

import '../support/course_progress_fake.dart';
import '../support/music_data_fakes.dart';
import '../support/prefs_fakes.dart';
import '../support/retry_fakes.dart';
import '../support/session_fakes.dart';

/// Only what this test looks at: the rest needs the storage of a device.
class _ForgetsCourses implements MusicLocalData {
  _ForgetsCourses(this._prefs);
  final PreferencesService _prefs;

  @override
  Future<void> erase(String userId) async {
    for (final key in CourseCompletion.keys) {
      await _prefs.remove(key);
      await _prefs.remove(CourseCompletion.keyOf(key, userId));
    }
  }

  @override
  Future<void> eraseSent(String userId) async {}
}

class _Network extends SteadyNetwork {
  const _Network(this.onOnline);
  @override
  final Stream<void> onOnline;
}

ProviderContainer _container({
  required bool online,
  required FakePreferencesService prefs,
  required FakeCourseProgress progress,
  FakeMusicDataService? musicData,
  HandRetryScheduler? retry,
  Stream<void> back = const Stream.empty(),
}) {
  final c = ProviderContainer(
    overrides: [
      preferencesServiceProvider.overrideWithValue(prefs),
      courseProgressServiceProvider.overrideWithValue(progress),
      canUseOnlineServicesProvider.overrideWithValue(online),
      connectivityServiceProvider.overrideWithValue(_Network(back)),
      retrySchedulerFactoryProvider.overrideWithValue(
        () => retry ?? HandRetryScheduler(),
      ),
      currentUserIdProvider.overrideWithValue(online ? 'u1' : null),
      musicDataServiceProvider.overrideWithValue(
        musicData ?? FakeMusicDataService(),
      ),
      musicLocalDataProvider.overrideWith(
        (ref) => _ForgetsCourses(ref.watch(preferencesServiceProvider)),
      ),
    ],
  );
  final sub = c.listen(courseCompletionProvider, (_, _) {});
  addTearDown(sub.close);
  // What a test started ends before its container does.
  addTearDown(() async {
    await _settle();
    c.dispose();
  });
  return c;
}

/// Turns of the event queue, not a delay: a busy machine changes nothing.
Future<void> _settle() => pumpEventQueue();

void main() {
  group('a lesson finished without the network', () {
    late FakeCourseProgress progress;
    late HandRetryScheduler retry;
    late StreamController<void> back;

    setUp(() async {
      progress = FakeCourseProgress();
      retry = HandRetryScheduler();
      back = StreamController<void>.broadcast();
      addTearDown(back.close);
      final c = _container(
        online: true,
        prefs: FakePreferencesService(),
        progress: progress,
        retry: retry,
        back: back.stream,
      );
      await _settle();
      progress.error = Exception('offline');
      await c.read(courseCompletionProvider.notifier).markCompleted('l1');
      expect(progress.recorded, isEmpty);
    });

    test('is sent when it is back', () async {
      progress.error = null;
      back.add(null);
      await _settle();
      expect(progress.recorded, ['l1']);
      expect(retry.pending, isNull);
    });

    test('is sent once when the network comes and goes', () async {
      progress.error = null;
      for (var i = 0; i < 10; i++) {
        back.add(null);
      }
      await _settle();
      expect(progress.recorded, ['l1']);
    });

    test('is sent later when it was announced too early', () async {
      back.add(null);
      await _settle();
      expect(progress.recorded, isEmpty);
      progress.error = null;
      await retry.elapse();
      expect(progress.recorded, ['l1']);
      expect(retry.pending, isNull);
    });
  });

  test('lessons from before an erasure are forgotten, not sent', () async {
    final progress = FakeCourseProgress();
    final prefs = FakePreferencesService({'courses.completed.v1': '["old"]'});
    final c = _container(
      online: true,
      prefs: prefs,
      progress: progress,
      musicData: FakeMusicDataService(mark: 5000),
    );
    await _settle();
    expect(progress.recorded, isEmpty);
    expect(c.read(courseCompletionProvider).isCompleted('old'), isFalse);

    // What comes after names the erasure, so that the server takes it.
    await c.read(courseCompletionProvider.notifier).markCompleted('new');
    expect(progress.recorded, ['new']);
    expect(progress.marks, [5000]);
    expect(prefs.store[MusicDataErasure.markKey('u1')], '5000');
  });

  test('the pieces of lessons follow the same rule', () async {
    final progress = FakeCourseProgress();
    final c = _container(
      online: true,
      prefs: FakePreferencesService({
        'courses.passed.v1': '["old"]',
        'courses.best.v1': '{"old": 90}',
        'courses.stepbest.v1': '{"old#1": 90}',
      }),
      progress: progress,
      musicData: FakeMusicDataService(mark: 5000),
    );
    await _settle();
    expect(progress.pieceRecorded, isEmpty);
    final state = c.read(courseCompletionProvider);
    expect(state.passed, isEmpty);
    expect(state.bestPct, isEmpty);
    expect(state.stepBest, isEmpty);

    await c
        .read(courseCompletionProvider.notifier)
        .recordPieceResult('new', stepIndex: 1, passed: true, syncPct: 84);
    expect(progress.pieceRecorded, [('new', true, 84.0)]);
    expect(progress.marks, [5000]);
  });

  group('several accounts on a device', () {
    final who = StateProvider<String?>((_) => null);
    late FakePreferencesService prefs;
    late FakeCourseProgress progress;
    late ProviderContainer c;

    Future<Set<String>> done(String? userId) async {
      c.read(who.notifier).state = userId;
      await _settle();
      return c.read(courseCompletionProvider).completed;
    }

    void open() {
      c = ProviderContainer(
        overrides: [
          preferencesServiceProvider.overrideWithValue(prefs),
          courseProgressServiceProvider.overrideWithValue(progress),
          canUseOnlineServicesProvider.overrideWith(
            (ref) => ref.watch(who) != null,
          ),
          connectivityServiceProvider.overrideWithValue(const SteadyNetwork()),
          retrySchedulerFactoryProvider.overrideWithValue(
            HandRetryScheduler.new,
          ),
          sessionNotifierProvider.overrideWith(FixedSession.new),
          currentUserIdProvider.overrideWith((ref) => ref.watch(who)),
          musicDataServiceProvider.overrideWithValue(FakeMusicDataService()),
        ],
      );
      addTearDown(c.dispose);
      c.listen(courseCompletionProvider, (_, _) {});
    }

    test('each has its own lessons', () async {
      prefs = FakePreferencesService();
      progress = FakeCourseProgress()..error = 'offline';
      open();
      await done('u1');
      await c.read(courseCompletionProvider.notifier).markCompleted('one');
      expect(await done('u2'), isEmpty);
      await c.read(courseCompletionProvider.notifier).markCompleted('two');
      expect(await done(null), isEmpty);
      expect(await done('u1'), {'one'});
      expect(c.read(courseCompletionProvider).unsent, {'one'});
    });

    test('those of nobody go to the first who signs in, and wait to be '
        'sent', () async {
      prefs = FakePreferencesService({
        'courses.completed.v1': '["old"]',
        'courses.stepbest.v1': '{"old#1": 90}',
      });
      progress = FakeCourseProgress()..error = 'offline';
      open();
      expect(await done(null), {'old'});
      expect(await done('u1'), {'old'});
      expect(c.read(courseCompletionProvider).unsent, {'old'});
      expect(c.read(courseCompletionProvider).stepBest, {'old#1': 90});
      expect(await done('u2'), isEmpty);
      expect(prefs.store, isNot(contains('courses.completed.v1')));
    });
  });

  test('signed in, server completions merge into local state', () async {
    final c = _container(
      online: true,
      prefs: FakePreferencesService(),
      progress: FakeCourseProgress(completed: {'x'}),
    );
    await _settle();
    expect(c.read(courseCompletionProvider).isCompleted('x'), isTrue);
  });

  test('a guest stays local (no server call)', () async {
    final progress = FakeCourseProgress();
    final c = _container(
      online: false,
      prefs: FakePreferencesService(),
      progress: progress,
    );
    await _settle();
    await c.read(courseCompletionProvider.notifier).markCompleted('z');
    expect(c.read(courseCompletionProvider).isCompleted('z'), isTrue);
    expect(progress.recorded, isEmpty); // never hit the server
  });

  test('signed in, completing a course records it on the server', () async {
    final progress = FakeCourseProgress();
    final c = _container(
      online: true,
      prefs: FakePreferencesService(),
      progress: progress,
    );
    await _settle();
    await c.read(courseCompletionProvider.notifier).markCompleted('a');
    expect(progress.recorded, contains('a'));
  });

  test(
    'local guest completions are pushed to the server after sign-in',
    () async {
      // The device already has a local completion; the server has none.
      final progress = FakeCourseProgress();
      final c = _container(
        online: true,
        prefs: FakePreferencesService({'courses.completed.v1': '["y"]'}),
        progress: progress,
      );
      await _settle();
      // The sync pushed the local-only completion up.
      expect(progress.recorded, contains('y'));
      expect(c.read(courseCompletionProvider).isCompleted('y'), isTrue);
    },
  );
}
