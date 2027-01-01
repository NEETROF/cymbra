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

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/components/opening_staff.dart';
import 'package:music/courses/course_manifest.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/painters/lesson_path_painter.dart';
import 'package:music/screens/learning_path_screen.dart';
import 'package:music/screens/lesson_player_screen.dart';
import 'package:music/services/connectivity_service.dart';
import 'package:music/services/course_catalog_service.dart';
import 'package:music/services/midi_service.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/state/recent_pieces.dart';

import '../support/fakes.dart';
import '../support/music_data_fakes.dart';
import '../support/played_samples.dart';
import '../support/prefs_fakes.dart';
import 'package:music/state/session_notifier.dart';
import '../support/session_fakes.dart';

class _FakeService implements CourseCatalogService {
  _FakeService(this.listings);
  final List<CourseListing> listings;
  @override
  Future<List<CourseListing>> listCourses() async => listings;
  @override
  Future<String?> getCourseManifestJson(String id) async => id == 'p1'
      ? '{"schemaVersion":2,"id":"p1","blocks":[{"type":"piece",'
            '"score":{"bundled":"au-clair-de-la-lune"},"hands":"right",'
            '"title":{"en":"Au clair de la lune"}}]}'
      : '{"schemaVersion":1,"id":"$id","blocks":['
            '{"type":"text","text":{"en":"hello"}}]}';
}

CourseListing _lesson(String id, String unit, int order, String title) =>
    CourseListing(
      id: id,
      schemaVersion: 2,
      unit: unit,
      unitTitle: {'en': unit == 'u1' ? 'First notes' : 'Rhythm'},
      sortOrder: order,
      title: {'en': title},
    );

final _listings = [
  _lesson('c1', 'u1', 101, 'The staff'),
  _lesson('c2', 'u1', 102, 'The treble clef'),
  _lesson('c3', 'u2', 201, 'The pulse'),
];

Future<void> _pump(
  WidgetTester tester, {
  FakePreferencesService? prefs,
  List<CourseListing>? listings,
  List<PlayedPiece> pieces = const [],
}) async {
  final midi = FakeMidiService();
  addTearDown(midi.close);
  final container = ProviderContainer(
    overrides: [
      sessionNotifierProvider.overrideWith(FixedSession.new),
      connectivityServiceProvider.overrideWithValue(const SteadyNetwork()),
      midiServiceProvider.overrideWithValue(midi),
      recentPiecesProvider.overrideWith(() => SampleRecentPieces(pieces)),
      courseCatalogServiceProvider.overrideWithValue(
        _FakeService(listings ?? _listings),
      ),
      preferencesServiceProvider.overrideWithValue(
        prefs ?? FakePreferencesService(),
      ),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: const LearningPathScreen(),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('groups lessons under their unit headers, in order', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.byKey(const Key('path-unit-u1')), findsOneWidget);
    expect(find.byKey(const Key('path-unit-u2')), findsOneWidget);
    expect(find.text('First notes'), findsOneWidget);
    expect(find.text('Rhythm'), findsOneWidget);
    expect(find.byKey(const Key('path-node-c1')), findsOneWidget);
    expect(find.byKey(const Key('path-node-c3')), findsOneWidget);
    // One staff, read from left to right.
    double left(String key) => tester.getTopLeft(find.byKey(Key(key))).dx;
    expect(left('path-node-c1'), lessThan(left('path-node-c2')));
    expect(left('path-node-c2'), lessThan(left('path-node-c3')));
  });

  testWidgets('marks completed lessons and highlights the next one', (
    tester,
  ) async {
    await _pump(
      tester,
      prefs: FakePreferencesService({'courses.completed.v1': '["c1"]'}),
    );
    final stages = [
      for (final paint in tester.widgetList<CustomPaint>(
        find.byType(CustomPaint),
      ))
        if (paint.painter case final LessonPathPainter painter)
          for (final note in painter.notes) note.stage,
    ];
    expect(stages, [LessonStage.done, LessonStage.next, LessonStage.later]);
    expect(find.text('1 lesson of 2'), findsOneWidget);
    expect(
      find.text('1 lesson done, the next one is waiting.'),
      findsOneWidget,
    );
  });

  testWidgets('the card starts the next lesson', (tester) async {
    await _pump(
      tester,
      prefs: FakePreferencesService({'courses.completed.v1': '["c1"]'}),
    );
    // The page scrolls on a screen this small.
    await tester.ensureVisible(find.byKey(const Key('path-start')));
    await tester.tap(find.byKey(const Key('path-start')));
    await tester.pump();
    await tester.pump();
    final lesson = tester.widget<LessonPlayerScreen>(
      find.byType(LessonPlayerScreen),
    );
    expect(lesson.courseId, 'c2');
  });

  testWidgets('a finished path says so and can be taken again', (tester) async {
    await _pump(
      tester,
      prefs: FakePreferencesService({
        'courses.completed.v1': '["c1","c2","c3"]',
      }),
    );
    expect(find.text('You finished every lesson.'), findsOneWidget);
    // Nothing to play nor to do again: these lessons have no exercise.
    expect(find.byKey(const Key('path-start')), findsNothing);
  });

  testWidgets('every node stays tappable — order guides, never locks', (
    tester,
  ) async {
    await _pump(tester);
    // Jump straight to a later unit's lesson.
    await tester.tap(find.byKey(const Key('path-node-c3')));
    await tester.pump();
    await tester.pump();
    expect(find.byType(LessonPlayerScreen), findsOneWidget);
  });

  // change: add-music-piece-lessons
  testWidgets('a unit done before its piece was added waits for the piece', (
    tester,
  ) async {
    await _pump(
      tester,
      listings: [
        ..._listings.take(2),
        _lesson('p1', 'u1', 107, 'Your turn'),
        _listings.last,
      ],
      prefs: FakePreferencesService({'courses.completed.v1': '["c1", "c2"]'}),
    );
    await tester.pump();
    expect(find.text('2 lessons of 3'), findsOneWidget);
    expect(
      find.text('2 lessons done, a piece is waiting for you.'),
      findsOneWidget,
    );
    // The piece, not the name of the lesson, over its first two measures.
    expect(find.text('Au clair de la lune'), findsOneWidget);
    expect(find.byType(OpeningStaff), findsOneWidget);
  });
}
