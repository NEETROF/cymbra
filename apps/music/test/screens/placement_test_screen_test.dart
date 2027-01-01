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

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/courses/course_manifest.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/painters/lesson_path_painter.dart';
import 'package:music/screens/learning_path_screen.dart';
import 'package:music/screens/lesson_player_screen.dart';
import 'package:music/screens/placement_test_screen.dart';
import 'package:music/services/audio_service.dart';
import 'package:music/services/connectivity_service.dart';
import 'package:music/services/course_catalog_service.dart';
import 'package:music/services/midi_service.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/src/rust/api/midi.dart' show MidiEvent, MidiEventKind;
import 'package:music/state/course_completion_notifier.dart';
import 'package:music/state/daily_session.dart';
import 'package:music/state/home_pieces.dart';
import 'package:music/state/path_placement.dart';
import 'package:music/state/recent_pieces.dart';
import 'package:music/state/today_ledger.dart';
import 'package:music/widgets/placement_question.dart';

import '../support/fakes.dart';
import '../support/lesson_driver.dart';
import '../support/music_data_fakes.dart';
import '../support/played_samples.dart';
import '../support/prefs_fakes.dart';
import 'package:music/state/session_notifier.dart';
import '../support/session_fakes.dart';

/// Seven units of two lessons: `u1a`, `u1b`, `u2a`...
class _Courses implements CourseCatalogService {
  const _Courses(this.units);
  final List<String> units;

  @override
  Future<List<CourseListing>> listCourses() async => [
    for (final (u, unit) in units.indexed)
      for (final (l, letter) in ['a', 'b'].indexed)
        CourseListing(
          id: '$unit$letter',
          schemaVersion: 2,
          unit: unit,
          unitTitle: {'en': 'Unit $unit'},
          sortOrder: u * 100 + l,
          title: {'en': 'Lesson $unit$letter'},
        ),
  ];

  @override
  Future<String?> getCourseManifestJson(String id) async =>
      '{"schemaVersion":2,"id":"$id","title":{"en":"Lesson $id"},"blocks":['
      '{"type":"text","text":{"en":"Read $id"}}]}';
}

const _units = ['u1', 'u2', 'u3', 'u4', 'u5', 'u6', 'u7'];

void main() {
  late FakeMidiService midi;

  Future<ProviderContainer> pump(
    WidgetTester tester, {
    Set<String> completed = const {},
    String? placedAt,
    List<String> units = _units,
  }) async {
    tester.view
      ..physicalSize = const Size(1440, 900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    midi = FakeMidiService();
    addTearDown(midi.close);
    final container = ProviderContainer(
      overrides: [
        sessionNotifierProvider.overrideWith(FixedSession.new),
        audioServiceProvider.overrideWithValue(RecordingAudioService()),
        connectivityServiceProvider.overrideWithValue(const SteadyNetwork()),
        courseCatalogServiceProvider.overrideWithValue(_Courses(units)),
        midiServiceProvider.overrideWithValue(midi),
        recentPiecesProvider.overrideWith(() => SampleRecentPieces(const [])),
        preferencesServiceProvider.overrideWithValue(
          FakePreferencesService({
            'courses.completed.v1': jsonEncode(completed.toList()),
            if (placedAt != null)
              todayLedgerKey(null): jsonEncode({
                'placement': [placedAt, 1, true],
              }),
          }),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale('en'),
          home: LearningPathScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  Future<ProviderContainer> takeTest(
    WidgetTester tester, [
    List<bool> answers = const [],
  ]) async {
    final container = await pump(tester);
    await tester.tap(find.byKey(const Key('placement-player')));
    await tester.pumpAndSettle();
    for (final passed in answers) {
      container.read(placementTestProvider.notifier).answer(passed: passed);
      await tester.pump();
    }
    return container;
  }

  String? placed(ProviderContainer container) =>
      container.read(todayLedgerProvider).placement?.lessonId;

  Future<void> play(WidgetTester tester, List<int> keys) async {
    for (final key in keys) {
      midi.emit(
        MidiEvent(
          kind: MidiEventKind.noteOn,
          pitch: key,
          velocity: 90,
          channel: 0,
          timestampMs: BigInt.zero,
        ),
      );
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 500));
  }

  /// A test left under way still watches its two minutes.
  Future<void> leave(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('lesson-leave')));
    await tester.pumpAndSettle();
  }

  group('the question', () {
    testWidgets('a beginner starts at the first lesson, asked once', (
      tester,
    ) async {
      final container = await pump(tester);
      expect(find.byType(PlacementQuestion), findsOneWidget);
      await tester.tap(find.byKey(const Key('placement-beginner')));
      await tester.pumpAndSettle();
      expect(find.byType(PlacementTestScreen), findsNothing);
      expect(placed(container), '');
      expect(container.read(acquiredLessonsProvider), isEmpty);
      expect(container.read(nextLessonProvider)?.lesson.id, 'u1a');
      expect(container.read(placementOfferedProvider), isFalse);
      expect(find.text('Take the test'), findsOneWidget);
    });

    testWidgets('its cross is an answer too', (tester) async {
      final container = await pump(tester);
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      expect(find.byType(PlacementQuestion), findsNothing);
      expect(placed(container), '');
    });

    testWidgets('nothing is asked once a lesson is done', (tester) async {
      await pump(tester, completed: {'u1a'});
      expect(find.byType(PlacementQuestion), findsNothing);
      expect(find.byKey(const Key('path-test')), findsOneWidget);
    });

    testWidgets('nothing is asked for a path the test does not know', (
      tester,
    ) async {
      await pump(tester, units: ['u1', 'x', 'u2']);
      expect(find.byType(PlacementQuestion), findsNothing);
      expect(find.byKey(const Key('path-test')), findsNothing);
    });
  });

  group('the notes', () {
    testWidgets('played on the instrument, one mistake is forgiven', (
      tester,
    ) async {
      final container = await takeTest(tester);
      expect(find.text('Exercise 1 of 6'), findsOneWidget);
      await play(tester, [64, 66, 67, 62, 65]);
      expect(container.read(placementTestProvider).answers, [true]);
      expect(find.text('Exercise 2 of 6'), findsOneWidget);
      await leave(tester);
    });

    testWidgets('two mistakes go on without a word', (tester) async {
      final container = await takeTest(tester);
      final driver = LessonDriver(tester);
      await driver.press('placement-keyboard', 66);
      expect(driver.keyboard('placement-keyboard').wrong, {66});
      await driver.press('placement-keyboard', 60);
      // What is played after the end does not count.
      await play(tester, [64, 67, 62, 65]);
      expect(container.read(placementTestProvider).answers, [false]);
      expect(find.text('Exercise 2 of 6'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await leave(tester);
    });

    testWidgets('two hands, in any order', (tester) async {
      final container = await takeTest(tester, [true, true, true]);
      await play(tester, [48, 48, 64]);
      final keyboard = LessonDriver(tester).keyboard('placement-keyboard');
      expect(keyboard.correct, {48, 64});
      await play(tester, [62, 55, 60, 48]);
      expect(container.read(placementTestProvider).answers, hasLength(4));
      expect(container.read(placementTestProvider).answers.last, isTrue);
      await leave(tester);
    });
  });

  testWidgets('a rhythm is judged at the end of its single pass', (
    tester,
  ) async {
    final container = await takeTest(tester, [true]);
    await tester.tap(find.byKey(const Key('rhythm-start')));
    await tester.pump();
    expect(find.byKey(const Key('rhythm-listen')), findsNothing);
    // Nothing is tapped.
    for (var i = 0; i < 90; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(container.read(placementTestProvider).answers, [true, false]);
    expect(find.text('Exercise 3 of 6'), findsOneWidget);
    await leave(tester);
  });

  group('the result', () {
    testWidgets('opens the first lesson of the unit found', (tester) async {
      final container = await takeTest(tester, [true, true, true]);
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.text('I don’t know'));
        await tester.pump();
      }
      expect(find.text('You start with the bass clef'), findsOneWidget);
      expect(find.textContaining('6 lessons'), findsOneWidget);
      expect(placed(container), 'u4a');
      await tester.tap(find.byKey(const Key('lesson-celebration-next')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<LessonPlayerScreen>(find.byType(LessonPlayerScreen))
            .courseId,
        'u4a',
      );
    });

    testWidgets('starts from the beginning after two failures', (tester) async {
      final container = await takeTest(tester, [false, false]);
      expect(find.text('Let’s start from the beginning'), findsOneWidget);
      expect(placed(container), 'u1a');
      await tester.tap(find.byKey(const Key('lesson-celebration-close')));
      await tester.pumpAndSettle();
      expect(find.text('Retake the test'), findsOneWidget);
      expect(find.text('Your first lesson is waiting.'), findsOneWidget);
    });

    testWidgets('comes at the end of the two minutes', (tester) async {
      final container = await takeTest(tester, [true, true]);
      await tester.pump(const Duration(minutes: 2));
      expect(find.text('Test finished'), findsOneWidget);
      expect(placed(container), 'u3a');
    });

    testWidgets('is the last unit when everything is passed', (tester) async {
      final container = await takeTest(tester, List.filled(6, true));
      expect(placed(container), 'u7a');
      expect(find.text('You start with intervals and chords'), findsOneWidget);
    });
  });

  testWidgets('leaving before the end changes nothing', (tester) async {
    final container = await pump(tester, placedAt: 'u4a');
    await tester.tap(find.byKey(const Key('path-test')));
    await tester.pumpAndSettle();
    container.read(placementTestProvider.notifier).answer(passed: false);
    await tester.pump();
    await tester.tap(find.byKey(const Key('lesson-leave')));
    await tester.pumpAndSettle();
    expect(find.byType(PlacementTestScreen), findsNothing);
    expect(placed(container), 'u4a');
    await tester.pump(const Duration(minutes: 3));
    expect(placed(container), 'u4a');
  });

  group('acquired lessons', () {
    List<LessonStage> stages(WidgetTester tester) => [
      for (final paint in tester.widgetList<CustomPaint>(
        find.byType(CustomPaint),
      ))
        if (paint.painter case final LessonPathPainter painter)
          for (final note in painter.notes) note.stage,
    ];

    testWidgets('are neither done nor proposed, and stay open', (tester) async {
      final container = await pump(tester, placedAt: 'u4a');
      expect(stages(tester).take(8), [
        ...List.filled(6, LessonStage.acquired),
        LessonStage.next,
        LessonStage.later,
      ]);
      expect(
        find.text('6 lessons already known, you start with the bass clef.'),
        findsOneWidget,
      );
      expect(container.read(courseCompletionProvider).completed, isEmpty);
      final next = container.read(nextLessonProvider)!;
      expect((next.lesson.id, next.step), ('u4a', PathStep.next));
      expect(
        [
          for (final a in container.read(dailySessionProvider)!.activities)
            if (a case LessonActivity(:final lesson)) lesson.id,
        ],
        ['u4a', 'u4b', 'u5a'],
      );
      final acquired = find.byKey(const Key('path-node-u3b'));
      await tester.ensureVisible(acquired);
      await tester.tap(acquired);
      await tester.pumpAndSettle();
      expect(find.byType(LessonPlayerScreen), findsOneWidget);
    });

    testWidgets('one taken again is done, and the path goes on where it was', (
      tester,
    ) async {
      final container = await pump(tester, placedAt: 'u4a', completed: {'u3a'});
      expect(container.read(acquiredLessonsProvider), {
        'u1a', 'u1b', 'u2a', 'u2b', 'u3b', //
      });
      final again = find.byKey(const Key('path-node-u3b'));
      await tester.ensureVisible(again);
      await tester.tap(again);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('lesson-next')));
      await tester.pumpAndSettle();
      expect(container.read(courseCompletionProvider).completed, {
        'u3a',
        'u3b',
      });
      // The only lesson of its unit that was not done: the next unit follows.
      expect(find.text('Chapter complete'), findsOneWidget);
      expect(find.textContaining('Unit u4'), findsWidgets);
    });

    testWidgets('a lower result undoes no lesson', (tester) async {
      final container = await pump(tester, placedAt: 'u4a', completed: {'u4a'});
      await container.read(todayLedgerProvider.notifier).place('u2a');
      await tester.pumpAndSettle();
      expect(container.read(courseCompletionProvider).completed, {'u4a'});
      expect(container.read(acquiredLessonsProvider), {'u1a', 'u1b'});
      expect(container.read(nextLessonProvider)?.lesson.id, 'u2a');
    });
  });
}
