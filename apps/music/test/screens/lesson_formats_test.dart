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

/// Every lesson that ships, step by step, and the path: nothing overflows,
/// whatever the format, the theme, the language and the size of the text.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/courses/course_manifest.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/screens/learning_path_screen.dart';
import 'package:music/screens/lesson_player_screen.dart';
import 'package:music/screens/placement_test_screen.dart';
import 'package:music/services/audio_service.dart';
import 'package:music/services/connectivity_service.dart';
import 'package:music/services/course_catalog_service.dart';
import 'package:music/services/midi_service.dart';
import 'package:music/services/notation_engine.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/state/path_placement.dart';
import 'package:music/state/placement_core.dart';

import '../support/fakes.dart';
import '../support/lesson_driver.dart';
import '../support/music_data_fakes.dart';
import '../support/notation_fakes.dart';
import '../support/prefs_fakes.dart';
import 'package:music/state/session_notifier.dart';
import '../support/session_fakes.dart';

class _Shipped implements CourseCatalogService {
  _Shipped(this.lessons);
  final Map<String, Map<String, dynamic>> lessons;

  @override
  Future<List<CourseListing>> listCourses() async => [
    for (final doc in lessons.values)
      CourseListing(
        id: doc['id'] as String,
        schemaVersion: doc['schemaVersion'] as int,
        unit: doc['unit'] as String,
        unitTitle: (doc['unitTitle'] as Map).cast<String, String>(),
        sortOrder: doc['sortOrder'] as int,
        title: (doc['title'] as Map).cast<String, String>(),
      ),
  ];

  @override
  Future<String?> getCourseManifestJson(String id) async =>
      jsonEncode(lessons[id]!['content']);
}

void main() {
  final lessons = {
    for (final file
        in Directory('../../backend/content/courses')
            .listSync()
            .whereType<File>()
            .where((file) => file.path.endsWith('.json'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path)))
      file.uri.pathSegments.last.replaceAll('.json', ''):
          jsonDecode(file.readAsStringSync()) as Map<String, dynamic>,
  };

  Future<void> show(
    WidgetTester tester,
    Widget home,
    ({
      Size size,
      TargetPlatform platform,
      String locale,
      String theme,
      double text,
    })
    as,
  ) async {
    tester.view
      ..physicalSize = as.size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = as.text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final midi = FakeMidiService(ports: ['Piano'], connected: 'Piano');
    addTearDown(midi.close);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          sessionNotifierProvider.overrideWith(FixedSession.new),
          courseCatalogServiceProvider.overrideWithValue(_Shipped(lessons)),
          preferencesServiceProvider.overrideWithValue(
            FakePreferencesService({'app_theme': as.theme}),
          ),
          audioServiceProvider.overrideWithValue(RecordingAudioService()),
          connectivityServiceProvider.overrideWithValue(const SteadyNetwork()),
          midiServiceProvider.overrideWithValue(midi),
          notationEngineProvider.overrideWithValue(FakeNotationEngine()),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale(as.locale),
          home: home,
        ),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  for (final as in const [
    (
      size: Size(740, 360),
      platform: TargetPlatform.android,
      locale: 'it',
      theme: 'dark',
      text: 1.3,
    ),
    (
      size: Size(956, 440),
      platform: TargetPlatform.iOS,
      locale: 'es',
      theme: 'light',
      text: 1.0,
    ),
    (
      size: Size(1376, 1032),
      platform: TargetPlatform.iOS,
      locale: 'en',
      theme: 'light',
      text: 1.3,
    ),
    (
      size: Size(1100, 700),
      platform: TargetPlatform.macOS,
      locale: 'fr',
      theme: 'dark',
      text: 1.0,
    ),
  ]) {
    final name = '${as.size}, ${as.locale}, text ${as.text}';

    testWidgets('the path: $name', (tester) async {
      debugDefaultTargetPlatformOverride = as.platform;
      await show(tester, const LearningPathScreen(), as);
      expect(tester.takeException(), isNull, reason: 'the question');
      await tester.tap(find.byKey(const Key('placement-beginner')));
      await tester.pumpAndSettle();
      debugDefaultTargetPlatformOverride = null;
      expect(tester.takeException(), isNull);
      final start = find.byKey(const Key('path-start'));
      // A large text on a small phone makes the page scroll.
      await tester.ensureVisible(start);
      await tester.pump();
      expect(start.hitTestable(), findsOneWidget);
    });

    testWidgets('the placement test: $name', (tester) async {
      debugDefaultTargetPlatformOverride = as.platform;
      final broken = <String>[];
      // Every result, from the first unit to the last.
      for (var passed = 0; passed <= placementExercises.length; passed++) {
        await show(tester, const LearningPathScreen(), as);
        await tester.tap(find.byKey(const Key('placement-player')));
        await tester.pumpAndSettle();
        final test = ProviderScope.containerOf(
          tester.element(find.byType(PlacementTestScreen)),
        ).read(placementTestProvider.notifier);
        void look(String where) {
          if (tester.takeException() case final Object error) {
            broken.add('$passed, $where: ${'$error'.split('\n').first}');
          }
        }

        for (var i = 0; i < passed; i++) {
          look('exercise $i');
          test.answer(passed: true);
          await tester.pump();
        }
        while (find.byKey(const Key('lesson-skip')).evaluate().isNotEmpty) {
          look('an exercise');
          await tester.tap(find.byKey(const Key('lesson-skip')));
          await tester.pump();
        }
        look('result');
        for (final key in ['close', 'next']) {
          final button = find.byKey(Key('lesson-celebration-$key'));
          if (button.hitTestable().evaluate().isEmpty) {
            broken.add('$passed: no $key');
          }
        }
        await tester.tap(find.byKey(const Key('lesson-celebration-close')));
        await tester.pumpAndSettle();
        look('path');
      }
      await tester.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = null;
      expect(broken, isEmpty);
    });

    testWidgets('every step of every lesson: $name', (tester) async {
      debugDefaultTargetPlatformOverride = as.platform;
      final broken = <String>[];
      for (final MapEntry(key: id, value: doc) in lessons.entries) {
        await show(tester, LessonPlayerScreen(courseId: id), as);
        final blocks = (doc['content'] as Map)['blocks'] as List;
        for (var step = 0; step < blocks.length; step++) {
          if (tester.takeException() case final Object error) {
            broken.add('$id, step $step: ${'$error'.split('\n').first}');
          }
          await LessonDriver(tester).pass(1);
        }
        final end = find.byKey(const Key('lesson-celebration-close'));
        if (end.hitTestable().evaluate().isEmpty) broken.add('$id: no end');
        if (tester.takeException() case final Object error) {
          broken.add('$id, end: ${'$error'.split('\n').first}');
        }
      }
      await tester.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = null;
      expect(broken, isEmpty);
    });
  }
}
