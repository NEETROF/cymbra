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
import 'package:music/components/score_curve.dart';
import 'package:music/components/score_panel.dart';
import 'package:music/components/score_rows.dart';
import 'package:music/screens/my_scores_screen.dart';
import 'package:music/state/app_area.dart';
import 'package:music/state/now_provider.dart';
import 'package:music/state/recent_pieces.dart';
import 'package:music/state/session_notifier.dart';

import '../support/localized.dart';
import '../support/played_samples.dart';

/// Every piece played, by group (change: add-music-practice-places).
void main() {
  const desktop = Size(1224, 900);
  const phone = Size(820, 440);
  late ProviderContainer container;

  Future<void> pump(
    WidgetTester tester,
    List<PlayedPiece> pieces, {
    Size size = desktop,
    double textScale = 1,
    String language = 'en',
    bool drums = false,
    bool account = true,
    Set<String> offline = const {},
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    container = ProviderContainer(
      overrides: [
        ...playedOverrides(
          () => SampleRecentPieces(pieces),
          offline: offline,
          drums: drums,
        ),
        nowFnProvider.overrideWithValue(() => playedNow),
        canUseOnlineServicesProvider.overrideWithValue(account),
      ],
    );
    addTearDown(container.dispose);
    container.listen(currentAreaProvider, (_, _) {});
    // Nothing of a page shown before stays.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: localizedApp(const MyScoresScreen(), locale: Locale(language)),
      ),
    );
    await tester.pumpAndSettle();
  }

  List<String> rows(WidgetTester tester) => [
    for (final row in tester.widgetList<ScoreRow>(
      find.byType(ScoreRow, skipOffstage: false),
    ))
      row.title,
  ];
  List<String> headers(WidgetTester tester) => [
    for (final header in tester.widgetList<ScoreGroupHeader>(
      find.byType(ScoreGroupHeader, skipOffstage: false),
    ))
      header.title,
  ];
  ScorePanel panel(WidgetTester tester) =>
      tester.widget<ScorePanel>(find.byType(ScorePanel));

  testWidgets('the pieces are in their groups, the latest in detail', (
    tester,
  ) async {
    await pump(tester, drawnPlayed(), size: const Size(1224, 2400));
    expect(headers(tester), [
      'In progress',
      'To polish',
      'Set aside',
      'Mastered',
    ]);
    expect(rows(tester).take(3), [
      'Arabesque n° 1',
      'Gymnopédie n° 1',
      'Frère Jacques',
    ]);
    expect(rows(tester).last, 'Lettre à Élise');
    expect(panel(tester).title, 'Arabesque n° 1');
    await tester.tap(find.byKey(const Key('score-catalog-Lettre à Élise')));
    await tester.pumpAndSettle();
    expect(panel(tester).title, 'Lettre à Élise');
    expect(panel(tester).score, '94%');
    expect(panel(tester).scoreText, 'Mastered');
  });

  testWidgets('a filter keeps one group, and the detail follows', (
    tester,
  ) async {
    for (final size in [desktop, phone]) {
      await pump(tester, drawnPlayed(), size: size);
      await tester.ensureVisible(find.byKey(const Key('scores-mastered')));
      await tester.tap(find.byKey(const Key('scores-mastered')));
      await tester.pumpAndSettle();
      expect(rows(tester), ['Lettre à Élise']);
      expect(panel(tester).title, 'Lettre à Élise');
      await tester.tap(find.byKey(const Key('scores-setAside')));
      await tester.pumpAndSettle();
      expect(rows(tester), ['Prélude en mi mineur']);
    }
  });

  testWidgets('a group without any piece leaves the page empty, not broken', (
    tester,
  ) async {
    await pump(tester, drawnPlayed().take(2).toList());
    await tester.tap(find.byKey(const Key('scores-mastered')));
    await tester.pumpAndSettle();
    expect(rows(tester), isEmpty);
    expect(find.byType(ScorePanel), findsNothing);
  });

  testWidgets('the order can be changed', (tester) async {
    await pump(tester, drawnPlayed());
    for (final (order, first) in [
      ('Best scores', ['Gymnopédie n° 1', 'Arabesque n° 1', 'Frère Jacques']),
      ('By title', ['Arabesque n° 1', 'Frère Jacques', 'Gymnopédie n° 1']),
      ('Most recent', ['Arabesque n° 1', 'Gymnopédie n° 1', 'Frère Jacques']),
    ]) {
      await tester.tap(
        find.bySemanticsLabel(RegExp('Order of the pieces')).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(order).last);
      await tester.pumpAndSettle();
      expect(rows(tester).take(3), first, reason: order);
    }
  });

  testWidgets('a score of one hand is under its name, and says what frees the '
      'place', (tester) async {
    await pump(tester, [
      playedSample(
        'Arabesque n° 1',
        playedNow,
        [],
        holds: true,
        part: (part: (hand: 'right', muted: const {}), score: 85),
      ),
    ]);
    expect(panel(tester).scoreTitle, 'Right hand');
    expect(panel(tester).score, '85%');
    expect(panel(tester).scoreText, 'With both hands, 60% frees the spot');
    expect(find.byType(ScoreCurve), findsNothing);
  });

  testWidgets('90 % slowly is not mastered, and says so', (tester) async {
    await pump(tester, [
      playedSample('Arabesque n° 1', playedNow, [92]),
    ]);
    expect(headers(tester), ['To polish']);
    expect(panel(tester).scoreText, isNot('Mastered'));
    expect(panel(tester).scoreText, contains('90%'));
  });

  testWidgets('a piece never finished is not listed', (tester) async {
    await pump(tester, [playedSample('Arabesque n° 1', playedNow, [])]);
    expect(find.text('No score yet'), findsOneWidget);
    await tester.tap(find.text('Choose a piece'));
    await tester.pumpAndSettle();
    expect(container.read(currentAreaProvider), AppArea.catalogue);
  });

  testWidgets('offline, a piece that is absent waits for the network', (
    tester,
  ) async {
    await pump(
      tester,
      drawnPlayed().take(2).toList(),
      offline: {'catalog-Arabesque n° 1'},
    );
    expect(find.text('When back online'), findsOneWidget);
    expect(find.byKey(const Key('scores-play')), findsNothing);
    await tester.tap(find.byKey(const Key('score-catalog-Gymnopédie n° 1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('scores-play')), findsOneWidget);
  });

  testWidgets('the ranking needs an account', (tester) async {
    await pump(tester, drawnPlayed());
    expect(find.byIcon(Icons.emoji_events_outlined), findsOneWidget);
    await pump(tester, drawnPlayed(), account: false);
    expect(find.byIcon(Icons.emoji_events_outlined), findsNothing);
  });

  // An overflow fails the test by itself.
  testWidgets('it fits small screens, larger texts and every language', (
    tester,
  ) async {
    for (final language in ['en', 'fr', 'es', 'it']) {
      for (final size in const [
        Size(589, 320),
        Size(662, 360),
        phone,
        Size(544, 1133),
        Size(824, 768),
        desktop,
      ]) {
        for (final textScale in [1.0, 1.3]) {
          for (final pieces in [drawnPlayed(), const <PlayedPiece>[]]) {
            await pump(
              tester,
              pieces,
              size: size,
              textScale: textScale,
              language: language,
              offline: {'catalog-Arabesque n° 1'},
            );
            expect(
              tester.takeException(),
              isNull,
              reason: '$language $size $textScale ${pieces.length}',
            );
          }
        }
      }
    }
  });
}
