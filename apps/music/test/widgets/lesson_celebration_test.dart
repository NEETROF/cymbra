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
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/painters/lesson_path_painter.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/theme/redesign_theme.dart';
import 'package:music/widgets/lesson_celebration.dart';

import '../support/prefs_fakes.dart';

void main() {
  late List<String> calls;

  Future<void> show(
    WidgetTester tester, {
    Size size = const Size(852, 393),
    double textScale = 1,
    int gated = 4,
    String? next = 'Do, fa, sol : les trois piliers',
  }) async {
    calls = [];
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
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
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

  testWidgets('a lesson without exercises has no count', (tester) async {
    await show(tester, gated: 0);
    expect(find.byKey(const Key('lesson-celebration-stat')), findsNothing);
  });
}
