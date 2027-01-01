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
import 'package:flutter_test/flutter_test.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/painters/lesson_keyboard_painter.dart';
import 'package:music/theme/cymbra_metrics.dart';
import 'package:music/theme/redesign_theme.dart';
import 'package:music/widgets/lesson_keyboard.dart';
import 'package:music/widgets/lesson_path_staff.dart';

void main() {
  Future<void> show(WidgetTester tester, Widget child) => tester.pumpWidget(
    MaterialApp(
      theme: redesignThemeData(Brightness.light, CymbraMetrics.large),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );

  void reduce(WidgetTester tester) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }

  for (final reduced in [false, true]) {
    testWidgets('the key to play ${reduced ? 'stays still' : 'breathes'}', (
      tester,
    ) async {
      if (reduced) reduce(tester);
      await show(
        tester,
        const SizedBox(
          height: 300,
          child: LessonKeyboard(hinted: {60}, rangeTargets: [60]),
        ),
      );
      var most = 0.0;
      for (var i = 0; i < 100; i++) {
        await tester.pump(const Duration(milliseconds: 5));
        final painter = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((paint) => paint.painter)
            .whereType<LessonKeyboardPainter>()
            .single;
        if (painter.pulse > most) most = painter.pulse;
      }
      expect(most, reduced ? 0 : greaterThan(.5));
      await tester.pumpAndSettle();
    });

    testWidgets('the path ${reduced ? 'shows' : 'glides to'} the next lesson', (
      tester,
    ) async {
      if (reduced) reduce(tester);
      Widget path(String next) => LessonPathStaff(
        units: [
          PathStaffUnit(
            slug: 'u',
            title: 'Unit',
            lessons: [
              for (var i = 0; i < 30; i++)
                (id: '$i', title: 'Lesson $i', done: false, acquired: false),
            ],
          ),
        ],
        nextId: next,
        onOpen: (_) {},
      );
      await show(tester, path('10'));
      double at() => tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .pixels;
      final before = at();
      await show(tester, path('15'));
      await tester.pump();
      final first = at();
      await tester.pump(const Duration(milliseconds: 450));
      final last = at();
      expect(last, greaterThan(before));
      expect(first, reduced ? last : before);
      await tester.pump(const Duration(seconds: 1));
    });
  }
}
