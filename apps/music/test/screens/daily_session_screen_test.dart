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

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/components/day_card.dart';
import 'package:music/painters/celebration_motion.dart';
import 'package:music/state/day_goal_cue.dart';
import 'package:music/components/pick_window.dart';
import 'package:music/components/practice_ring.dart';
import 'package:music/courses/course_manifest.dart';
import 'package:music/screens/learning_path_screen.dart';
import 'package:music/screens/lesson_player_screen.dart';
import 'package:music/services/audio_service.dart';
import 'package:music/services/connectivity_service.dart';
import 'package:music/services/course_catalog_service.dart';
import 'package:music/services/midi_service.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/state/course_completion_notifier.dart';
import 'package:music/state/daily_session.dart';
import 'package:music/state/daily_session_core.dart';
import 'package:music/state/home_pieces.dart';
import 'package:music/state/now_provider.dart';
import 'package:music/state/performance_scoring.dart';
import 'package:music/state/player_data.dart';
import 'package:music/state/player_notifier.dart';
import 'package:music/state/recent_pieces.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/state/streak_notifier.dart';
import 'package:music/state/today_ledger.dart';
import 'package:music/services/streak_service.dart';
import 'package:music/widgets/midnight_listener.dart';
import 'package:music/widgets/played_piece_listener.dart';

import '../support/fakes.dart';
import '../support/localized.dart';
import '../support/music_data_fakes.dart';
import '../support/played_samples.dart';
import '../support/prefs_fakes.dart';
import 'package:music/state/session_notifier.dart';
import '../support/session_fakes.dart';

/// Lessons with one exercise, a question about the staff above it.
class _Courses implements CourseCatalogService {
  @override
  Future<List<CourseListing>> listCourses() async => [
    for (var i = 1; i <= 4; i++)
      CourseListing(
        id: 'l$i',
        schemaVersion: 2,
        unit: 'u',
        unitTitle: const {'en': 'First notes'},
        sortOrder: i,
        title: {'en': 'Lesson $i'},
      ),
  ];

  @override
  Future<String?> getCourseManifestJson(String id) async =>
      '{"schemaVersion":2,"id":"$id","summary":{"en":"About $id"},"blocks":['
      '{"type":"text","text":{"en":"Read $id"}},'
      '{"type":"nameNote","notes":["G4"],"prompt":{"en":"Name it"}}]}';
}

class _Days extends Streak {
  @override
  Future<StreakView> build() async => StreakView.none.copyWith(current: 5);
}

/// A player told when it plays.
class _Player extends Player {
  @override
  PlayerData build() => const PlayerData();

  void playing(bool playing) => state = state.copyWith(isPlaying: playing);
}

void main() {
  late DateTime now;
  setUp(() => now = DateTime(2026, 12, 31, 10));

  Future<ProviderContainer> pump(
    WidgetTester tester, {
    Set<String> completed = const {},
    List<PlayedPiece> pieces = const [],
    Size size = const Size(1440, 900),
    Widget? home,
    List<Override> overrides = const [],
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final midi = FakeMidiService();
    addTearDown(midi.close);
    final container = ProviderContainer(
      overrides: [
        sessionNotifierProvider.overrideWith(FixedSession.new),
        audioServiceProvider.overrideWithValue(RecordingAudioService()),
        connectivityServiceProvider.overrideWithValue(const SteadyNetwork()),
        courseCatalogServiceProvider.overrideWithValue(_Courses()),
        midiServiceProvider.overrideWithValue(midi),
        nowFnProvider.overrideWithValue(() => now),
        preferencesServiceProvider.overrideWithValue(
          FakePreferencesService({
            'courses.completed.v1':
                '[${completed.map((id) => '"$id"').join(',')}]',
          }),
        ),
        recentPiecesProvider.overrideWith(() => SampleRecentPieces(pieces)),
        streakProvider.overrideWith(_Days.new),
        unreachablePiecesProvider.overrideWith((ref) async => const {}),
        scoreSourceProvider.overrideWithValue(FakeScoreSource()),
        ...overrides,
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: localizedApp(
          home ?? const LearningPathScreen(),
          locale: const Locale('en'),
        ),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    return container;
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  final started = playedSample('Gymnopédie n° 1', DateTime(2026, 12, 30), [
    52,
  ], holds: true);

  testWidgets('the very first day: the three first lessons, numbered', (
    tester,
  ) async {
    await pump(tester);
    for (var i = 1; i <= 3; i++) {
      expect(find.byKey(Key('session-lesson:l$i')), findsOneWidget);
      expect(find.text('Lesson $i'), findsWidgets);
    }
    expect(find.byKey(const Key('session-lesson:l4')), findsNothing);
    expect(find.text('0 of 2'), findsOneWidget);
    expect(find.text('About l1'), findsOneWidget);
  });

  testWidgets('then a lesson, a piece in progress and a review', (
    tester,
  ) async {
    final container = await pump(tester, completed: {'l1'}, pieces: [started]);
    final session = container.read(dailySessionProvider)!;
    expect(session.activities, [
      isA<LessonActivity>().having((a) => a.lesson.id, 'lesson', 'l2'),
      isA<PieceActivity>(),
      isA<ReviewActivity>().having((a) => a.lesson.id, 'lesson', 'l1'),
    ]);
    // The lesson done, the paper goes on with the piece.
    await container.read(todayLedgerProvider.notifier).markLesson('l2');
    await tester.pump();
    await tester.pump();
    expect(find.text('Piece · 52%'), findsOneWidget);
    expect(find.text('1 of 2'), findsOneWidget);
  });

  testWidgets('any activity opens by touching it, and a review is one '
      'exercise that ticks itself', (tester) async {
    final container = await pump(tester, completed: {'l1'}, pieces: [started]);
    await tap(tester, find.byKey(const Key('session-review:l1')));
    final player = tester.widget<LessonPlayerScreen>(
      find.byType(LessonPlayerScreen),
    );
    expect((player.courseId, player.review), ('l1', true));
    // Straight to the exercise.
    expect(find.text('Read l1'), findsNothing);
    await tap(tester, find.text('G'));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(LessonPlayerScreen), findsNothing);
    expect(
      container.read(todayLedgerProvider).done.map((a) => (a.kind, a.id)),
      [(ActivityKind.review, 'l1')],
    );
    expect(find.text('1 of 2'), findsOneWidget);
  });

  testWidgets('the goal reached: the days in a row and what is left', (
    tester,
  ) async {
    final container = await pump(tester, completed: {'l1'}, pieces: [started]);
    final ledger = container.read(todayLedgerProvider.notifier);
    await ledger.markLesson('l2');
    await ledger.markReview('l1');
    await tester.pump();
    await tester.pump();
    expect(find.text('That’s it for today'), findsOneWidget);
    expect(
      find.text('5 days in a row. If you want more, there is a piece left.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('session-more')), findsOneWidget);
    await ledger.markPiece(sessionPieceId(started.entry));
    await tester.pump();
    await tester.pump();
    expect(
      find.text('5 days in a row. Come back tomorrow for more.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('session-more')), findsNothing);
    // Once the ring is closed.
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('2 of 2'), findsOneWidget);
  });

  for (final size in const [Size(1440, 900), Size(956, 440)]) {
    testWidgets('the goal changes in its window, $size', (tester) async {
      final container = await pump(tester, size: size);
      await tap(tester, find.byKey(const Key('session-goal')));
      expect(find.byType(PickWindow), findsOneWidget);
      await tap(tester, find.byKey(const Key('session-goal-3')));
      expect(find.byType(PickWindow), findsNothing);
      expect(container.read(todayLedgerProvider).activities, 3);
      expect(find.text('0 of 3'), findsOneWidget);
    });
  }

  testWidgets('the goal is never more than there is to do', (tester) async {
    final container = await pump(
      tester,
      completed: {'l1', 'l2', 'l3', 'l4'},
      pieces: [started],
      overrides: [
        reviewsOfSessionProvider.overrideWith((ref) async => const []),
      ],
    );
    final session = container.read(dailySessionProvider)!;
    expect(session.activities, hasLength(1));
    expect(session.goal, 1);
  });

  testWidgets('a lesson done for the first time ticks itself, not again', (
    tester,
  ) async {
    final container = await pump(tester, completed: {'l1'});
    Future<void> skipThrough(String id) async {
      await tap(tester, find.byKey(Key('path-node-$id')));
      await tap(tester, find.byKey(const Key('lesson-next')));
      // Skipping is offered after a while.
      await tester.pump(const Duration(minutes: 1));
      await tester.pump();
      await tap(tester, find.byKey(const Key('lesson-skip')));
      await tap(tester, find.byKey(const Key('lesson-celebration-close')));
    }

    await skipThrough('l1');
    expect(container.read(todayLedgerProvider).done, isEmpty);
    await skipThrough('l2');
    expect(container.read(todayLedgerProvider).done.single.id, 'l2');
    expect(container.read(courseCompletionProvider).completed, {'l1', 'l2'});
  });

  testWidgets('a new session starts at midnight while the app is open', (
    tester,
  ) async {
    now = DateTime(2026, 12, 31, 23, 59);
    final container = await pump(
      tester,
      completed: {'l1'},
      home: const MidnightListener(child: LearningPathScreen()),
    );
    await container.read(todayLedgerProvider.notifier).markReview('l1');
    await tester.pump();
    expect(find.text('1 of 2'), findsOneWidget);
    now = DateTime(2027, 1, 1, 0, 0, 1);
    await tester.pump(const Duration(seconds: 62));
    await tester.pump();
    expect(container.read(localDayProvider), '2027-01-01');
    expect(find.text('0 of 2'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a piece in progress played to its end ticks itself', (
    tester,
  ) async {
    final container = await pump(
      tester,
      pieces: [started],
      home: const PlayedPieceListener(child: SizedBox()),
    );
    await container.read(recentPiecesProvider.future);
    container.read(selectedScoreProvider.notifier).select(started.entry);
    container.read(performanceScorerProvider.notifier)
      ..startRun(
        pieceId: 'p',
        title: 'p',
        hands: 'both',
        speed: 1,
        notes: const [TimedNote(pitch: 60, startMs: 0, durationMs: 100)],
      )
      ..finishRun((emission: 5000, heard: 5000), waitMode: false);
    await tester.pump();
    expect(container.read(todayLedgerProvider).done.map((a) => a.kind), [
      ActivityKind.piece,
    ]);
    await tester.pumpWidget(const SizedBox());
    container.dispose();
    await tester.pump(const Duration(minutes: 1));
  });

  testWidgets('a piece is ticked after three minutes of play, pauses aside', (
    tester,
  ) async {
    final container = await pump(
      tester,
      pieces: [started],
      home: const PlayedPieceListener(child: SizedBox()),
      overrides: [playerProvider.overrideWith(_Player.new)],
    );
    await container.read(recentPiecesProvider.future);
    container.read(selectedScoreProvider.notifier).select(started.entry);
    final player = container.read(playerProvider.notifier) as _Player;
    TodayState today() => container.read(todayLedgerProvider);
    final id = sessionPieceId(started.entry);

    player.playing(true);
    await tester.pump(const Duration(seconds: 100));
    player.playing(false);
    await tester.pump(const Duration(minutes: 5));
    expect(today().practiceOf(id), const Duration(seconds: 100));
    expect(today().done, isEmpty);

    player.playing(true);
    for (var i = 0; i < 16; i++) {
      await tester.pump(const Duration(seconds: 5));
    }
    expect(today().done.map((a) => a.id), [id]);
    await tester.pumpWidget(const SizedBox());
    container.dispose();
    await tester.pump(const Duration(minutes: 1));
  });

  for (final (size, before, after) in const [
    (
      Size(1440, 900),
      'Erik Satie\nPlay it for 3 minutes, or to the end.',
      '1 more minute, or to the end.',
    ),
    (
      Size(956, 440),
      'Piece · 3 minutes, or to the end',
      '1 more minute, or to the end',
    ),
  ]) {
    testWidgets('the paper says how long to play a piece, $size', (
      tester,
    ) async {
      final container = await pump(
        tester,
        completed: {'l1', 'l2', 'l3', 'l4'},
        pieces: [started],
        size: size,
      );
      expect(find.text(before), findsOneWidget);
      await container
          .read(todayLedgerProvider.notifier)
          .practise(
            sessionPieceId(started.entry),
            const Duration(seconds: 125),
          );
      await tester.pump();
      expect(find.text(after), findsOneWidget);
      expect(
        tester.widget<PracticeRing>(find.byType(PracticeRing)).value,
        closeTo(125 / 180, .001),
      );
    });
  }

  testWidgets('the easiest piece comes first, then the shortest', (
    tester,
  ) async {
    PlayedPiece piece(String id, PracticeLevel level, int? measures) =>
        started.copyWith(
          entry: CatalogEntry(
            id: id,
            title: id,
            composer: '',
            assetPath: '',
            level: level,
            measureCount: measures,
          ),
        );
    final container = await pump(
      tester,
      pieces: [
        piece('fugue', PracticeLevel.advanced, 244),
        piece('unknown', PracticeLevel.beginner, null),
        piece('long', PracticeLevel.beginner, 60),
        piece('short', PracticeLevel.beginner, 16),
      ],
    );
    expect(container.read(piecesOfSessionProvider).map((p) => p.entry.id), [
      'short',
      'long',
      'unknown',
      'fugue',
    ]);
  });

  group('the goal of the day', () {
    GoalMotion? motion(WidgetTester tester) =>
        tester.widget<GoalRing>(find.byType(GoalRing)).motion;

    Future<void> mark(
      WidgetTester tester,
      ProviderContainer container,
      String lesson,
    ) async {
      await container.read(todayLedgerProvider.notifier).markLesson(lesson);
      await tester.pump();
      await tester.pump();
    }

    testWidgets('is celebrated once, by the activity that reaches it', (
      tester,
    ) async {
      final container = await pump(tester);
      await mark(tester, container, 'l1');
      expect(motion(tester), isNull);
      await mark(tester, container, 'l2');
      // The ring is still open, and says so.
      expect(find.text('1 of 2'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1340));
      expect(motion(tester)?.isClosed, isTrue);
      expect(find.text('2 of 2'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(motion(tester), isNull);
      // One more activity changes nothing.
      await mark(tester, container, 'l3');
      expect(motion(tester), isNull);
      expect(container.read(dayGoalCueProvider), isFalse);
    });

    testWidgets('waits until the path is uncovered', (tester) async {
      final container = await pump(tester);
      await mark(tester, container, 'l1');
      final navigator = tester.state<NavigatorState>(
        find.byType(Navigator).first,
      );
      unawaited(
        navigator.push(
          MaterialPageRoute<void>(builder: (_) => const Scaffold()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await mark(tester, container, 'l2');
      await tester.pump(const Duration(seconds: 3));
      expect(container.read(dayGoalCueProvider), isTrue);
      navigator.pop();
      await tester.pump();
      await tester.pump();
      expect(container.read(dayGoalCueProvider), isFalse);
      expect(motion(tester)?.isClosed, isFalse);
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('lowered to what is done, is not celebrated', (tester) async {
      final container = await pump(tester);
      await mark(tester, container, 'l1');
      await container.read(todayLedgerProvider.notifier).setGoal(1);
      await tester.pump();
      await tester.pump();
      expect(find.text('1 of 1'), findsOneWidget);
      expect(motion(tester), isNull);
      expect(container.read(dayGoalCueProvider), isFalse);
    });

    testWidgets('shows its final picture when animations are reduced', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final container = await pump(tester);
      await mark(tester, container, 'l1');
      await mark(tester, container, 'l2');
      expect(motion(tester), isNull);
      expect(find.text('2 of 2'), findsOneWidget);
      expect(container.read(dayGoalCueProvider), isFalse);
    });
  });
}
