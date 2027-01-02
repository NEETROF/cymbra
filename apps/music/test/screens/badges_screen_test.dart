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
import 'package:music/components/badge_tile.dart';
import 'package:music/screens/badges_screen.dart';
import 'package:music/state/achievements_notifier.dart';

import '../support/profile_fixture.dart';
import '../support/profile_scope.dart';

const _en = Locale('en');

Finder _inPanel(String text) => find.descendant(
  of: find.byKey(const Key('badge-panel')),
  matching: find.text(text),
);

void main() {
  for (final (name, size) in [('phone', drawnPhone), ('large', drawnDesktop)]) {
    testWidgets('$name: every badge by family, the nearest one chosen', (
      tester,
    ) async {
      await pumpProfilePage(tester, const BadgesScreen(), size: size);

      expect(find.text('7 earned out of 16'), findsOneWidget);
      expect(find.byType(BadgeTile), findsNWidgets(16));
      for (final family in [
        'play',
        'consistency',
        'ranking',
        'contribution',
        'curation',
        'learning',
      ]) {
        expect(find.byKey(Key('badge-family-$family')), findsOneWidget);
      }
      expect(_inPanel('Regular II'), findsOneWidget);
      expect(_inPanel('10 days'), findsOneWidget);
      expect(_inPanel('50 days'), findsOneWidget);
      expect(_inPanel('200 days'), findsOneWidget);
      expect(_inPanel('19 days to go'), findsOneWidget);
    });
  }

  testWidgets('a badge tapped shows its own levels', (tester) async {
    await pumpProfilePage(tester, const BadgesScreen());
    await tester.tap(find.byKey(const Key('badge-tile-season_laureate')));
    await tester.pumpAndSettle();

    expect(_inPanel('Season laureate'), findsOneWidget);
    expect(_inPanel('Regular II'), findsNothing);
    expect(_inPanel('1 season'), findsOneWidget);
  });

  testWidgets('a narrow window puts the panel above the badges', (
    tester,
  ) async {
    await pumpProfilePage(
      tester,
      const BadgesScreen(),
      size: const Size(700, 690),
    );
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('badge-panel')), findsOneWidget);
    final family = find.byKey(const Key('badge-family-play'));
    await tester.scrollUntilVisible(
      family,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(family, findsOneWidget);
  });

  testWidgets('held upright, the panel stands under three badges a line', (
    tester,
  ) async {
    await pumpProfilePage(
      tester,
      const BadgesScreen(),
      size: const Size(601, 1133),
    );
    expect(find.text('7 of 16'), findsOneWidget);
    final tiles = find.byType(BadgeTile);
    double top(int i) => tester.getTopLeft(tiles.at(i)).dy;
    expect(top(2), top(0));
    expect(top(3), greaterThan(top(0)));
    final panel = find.byKey(const Key('badge-panel'));
    expect(tester.getTopLeft(panel).dy, greaterThan(top(3)));
    // The levels are on one line.
    expect(
      tester.getTopLeft(_inPanel('10 days')).dy,
      tester.getTopLeft(_inPanel('200 days')).dy,
    );
  });

  testWidgets('a badge earned since the last visit is new, once', (
    tester,
  ) async {
    final container = await pumpProfilePage(tester, const BadgesScreen());
    expect(find.text('New'), findsOneWidget);
    expect(
      await container.read(achievementsSeenProvider.future),
      DateTime(2026, 12, 9),
      reason: 'the visit is recorded',
    );
  });

  testWidgets('every level earned leaves the badge complete', (tester) async {
    await pumpProfilePage(
      tester,
      const BadgesScreen(),
      overrides: profileOverrides(
        locale: _en,
        achievements: FakeAchievementsService([
          drawnBadges().first.copyWith(earnedAt: null),
        ]),
      ),
    );
    expect(_inPanel('First performance'), findsOneWidget);
    expect(_inPanel('Earned'), findsWidgets);
  });

  testWidgets('no badge at all shows an empty page', (tester) async {
    await pumpProfilePage(
      tester,
      const BadgesScreen(),
      overrides: profileOverrides(
        locale: _en,
        achievements: FakeAchievementsService(const []),
      ),
    );
    expect(find.text('My badges'), findsOneWidget);
    expect(find.byKey(const Key('badge-panel')), findsNothing);
  });

  testWidgets('a failed read can be tried again', (tester) async {
    final service = FakeAchievementsService(null);
    await pumpProfilePage(
      tester,
      const BadgesScreen(),
      overrides: profileOverrides(locale: _en, achievements: service),
    );
    expect(find.byType(BadgeTile), findsNothing);
    service.badges = drawnBadges();
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.byType(BadgeTile), findsNWidgets(16));
  });
}
