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
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/painters/celebration_motion.dart';
import 'package:music/painters/lesson_path_painter.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/theme/redesign_theme.dart';
import 'package:music/widgets/lesson_celebration.dart';

import '../support/prefs_fakes.dart';

void main() {
  late List<String> calls;
  late int vibrations;

  LessonPathPainter painter(WidgetTester tester) =>
      tester
              .widget<CustomPaint>(
                find.byWidgetPredicate(
                  (w) => w is CustomPaint && w.painter is LessonPathPainter,
                ),
              )
              .painter!
          as LessonPathPainter;

  Future<void> show(
    WidgetTester tester, {
    Size size = const Size(852, 393),
    double textScale = 1,
    int gated = 4,
    String? next = 'Do, fa, sol : les trois piliers',
    LessonMilestone milestone = LessonMilestone.lesson,
    bool settled = true,
  }) async {
    calls = [];
    vibrations = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') vibrations++;
        return null;
      },
    );
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          preferencesServiceProvider.overrideWithValue(
            FakePreferencesService(),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('fr'),
          home: RedesignTheme(
            child: Scaffold(
              body: LessonCelebration(
                stages: const [
                  LessonStage.done,
                  LessonStage.next,
                  LessonStage.later,
                ],
                current: 0,
                unit: 0,
                flawless: 3,
                gated: gated,
                nextLessonTitle: next,
                onNext: () => calls.add('next'),
                onClose: () => calls.add('close'),
                milestone: milestone,
                unitTitle: 'La pulsation',
                nextUnitTitle: 'Toute la clé de sol',
                onChoosePiece: () => calls.add('choose'),
              ),
            ),
          ),
        ),
      ),
    );
    if (settled) await tester.pumpAndSettle();
  }

  for (final size in const [Size(740, 360), Size(852, 393), Size(1376, 1032)]) {
    for (final textScale in const [1.0, 1.3]) {
      testWidgets('everything holds and answers: $size, text $textScale', (
        tester,
      ) async {
        await show(tester, size: size, textScale: textScale);
        expect(tester.takeException(), isNull);
        expect(find.text('Leçon terminée'), findsOneWidget);
        expect(
          find.text('3 exercices sur 4 réussis du premier coup'),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('lesson-celebration-close')));
        await tester.tap(find.byKey(const Key('lesson-celebration-next')));
        expect(calls, ['close', 'next']);
      });
    }
  }

  testWidgets('after the last lesson, only the way back is offered', (
    tester,
  ) async {
    await show(tester, next: null);
    expect(find.byKey(const Key('lesson-celebration-next')), findsNothing);
    expect(find.byKey(const Key('lesson-celebration-close')), findsOneWidget);
  });

  testWidgets('it plays once, and its buttons answer from the start', (
    tester,
  ) async {
    await show(tester, settled: false);
    expect(painter(tester).notes.first.stage, LessonStage.next);
    await tester.tap(find.byKey(const Key('lesson-celebration-next')));
    expect(calls, ['next']);
    await tester.pump(const Duration(milliseconds: 260));
    expect(painter(tester).strings, isNotNull);
    expect(painter(tester).notes.first.scale, greaterThan(1.2));
    expect(painter(tester).notes[1].stage, LessonStage.later);
    await tester.pump(const Duration(milliseconds: 1740));
    expect(painter(tester).strings, isNull);
    expect(painter(tester).notes[1].stage, LessonStage.next);
    expect(vibrations, 1);
  });

  testWidgets('with animations reduced, the final picture shows at once', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await show(tester, milestone: LessonMilestone.unit, settled: false);
    expect(tester.hasRunningAnimations, isFalse);
    expect(painter(tester).closing?.grown, 1);
    expect(painter(tester).notes.first.stage, LessonStage.done);
  });

  testWidgets('a unit: its name, a double bar and the next unit', (
    tester,
  ) async {
    await show(tester, milestone: LessonMilestone.unit);
    expect(find.text('Chapitre terminé'), findsOneWidget);
    expect(
      find.text('« La pulsation » : tes 3 leçons sont faites.'),
      findsOneWidget,
    );
    expect(find.text('Suite : Toute la clé de sol'), findsOneWidget);
    expect(painter(tester).closing?.isFinal, isFalse);
  });

  testWidgets('the path: the final bar, and a piece to choose', (tester) async {
    await show(tester, milestone: LessonMilestone.path, next: null);
    expect(find.text('Parcours terminé'), findsOneWidget);
    expect(painter(tester).closing?.isFinal, isTrue);
    await tester.tap(find.text('Choisir un morceau'));
    expect(calls, ['choose']);
  });

  testWidgets('a lesson without exercises has no count', (tester) async {
    await show(tester, gated: 0);
    expect(find.byKey(const Key('lesson-celebration-stat')), findsNothing);
  });
}
