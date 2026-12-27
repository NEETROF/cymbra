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
import 'package:music/theme/cymbra_metrics.dart';
import 'package:music/theme/redesign_theme.dart';

import '../support/sample_home.dart';

void main() {
  Future<List<String>> pump(
    WidgetTester tester, {
    required Size size,
    bool drums = false,
    bool community = true,
    String language = 'en',
    double textScale = 1,
  }) async {
    final actions = <String>[];
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MaterialApp(
        locale: Locale(language),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: redesignThemeData(
          Brightness.dark,
          size.shortestSide < 600 ? CymbraMetrics.phone : CymbraMetrics.large,
        ),
        home: Scaffold(
          body: sampleHome(
            drums: drums,
            community: community,
            onAction: actions.add,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return actions;
  }

  const phone = Size(820, 440);
  const desktop = Size(1224, 900);

  testWidgets('every piece and card of the phone leads somewhere', (
    tester,
  ) async {
    final actions = await pump(tester, size: phone);
    await tester.tap(find.text('Resume'));
    await tester.tap(find.text('Play').first);
    await tester.tap(find.byTooltip('Replay Ode à la joie'));
    await tester.tap(find.text('All'));
    await tester.tap(find.text('Continue'));
    await tester.tap(find.text('Discord'));
    await tester.tap(find.byIcon(Icons.local_fire_department));
    await tester.tap(find.byIcon(Icons.person));
    expect(actions, [
      'Arabesque n° 1',
      'Gymnopédie n° 1',
      'Ode à la joie',
      'all',
      'lesson',
      'discord',
      'streak',
      'profile',
    ]);
  });

  testWidgets('the desktop shows the week and the invitation', (tester) async {
    final actions = await pump(tester, size: desktop);
    expect(find.text('4 days out of 7'), findsOneWidget);
    await tester.tap(find.byTooltip('Resume Frère Jacques'));
    await tester.tap(find.text('Join'));
    expect(actions, ['Frère Jacques', 'discord']);
  });

  testWidgets('the drums show the kit instead of the lesson', (tester) async {
    for (final size in [phone, desktop]) {
      final actions = await pump(tester, size: size, drums: true);
      expect(find.text('Next lesson'), findsNothing);
      await tester.tap(find.textContaining('Set up'));
      expect(actions, ['kit']);
    }
  });

  testWidgets('the community disappears when it cannot be opened', (
    tester,
  ) async {
    for (final size in [phone, desktop]) {
      await pump(tester, size: size, community: false);
      expect(find.byIcon(Icons.discord), findsNothing);
    }
  });

  testWidgets('scores are read out loud', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, size: phone);
    expect(find.bySemanticsLabel('Best score: 45%'), findsOneWidget);
    expect(find.bySemanticsLabel('Best score: 94%'), findsOneWidget);
    semantics.dispose();
  });

  // An overflow fails the test by itself.
  testWidgets('fits small and tall screens, in every language', (tester) async {
    for (final language in ['en', 'fr', 'es', 'it']) {
      for (final drums in [false, true]) {
        for (final size in const [
          Size(589, 320),
          Size(662, 360),
          phone,
          Size(824, 768),
          Size(832, 1366),
          desktop,
        ]) {
          await pump(tester, size: size, drums: drums, language: language);
        }
      }
    }
  });

  testWidgets('fits with texts at 130 %', (tester) async {
    for (final size in const [Size(662, 360), phone, Size(824, 768), desktop]) {
      for (final drums in [false, true]) {
        await pump(tester, size: size, drums: drums, textScale: 1.3);
      }
    }
  });
}
