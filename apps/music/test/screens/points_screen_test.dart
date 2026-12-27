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
import 'package:music/screens/points_screen.dart';
import 'package:music/services/curator_rewards_service.dart';

import '../support/profile_fixture.dart';
import '../support/profile_scope.dart';

const _en = Locale('en');

void main() {
  testWidgets('the balance, the scale and the movements', (tester) async {
    await pumpProfilePage(tester, const PointsScreen());

    expect(find.text('140'), findsOneWidget);
    expect(find.text('points to spend'), findsOneWidget);
    expect(find.text('Level 3'), findsOneWidget);
    expect(find.text('280 points to go'), findsOneWidget);
    expect(find.text('Play a piece at 60% or more'), findsOneWidget);
    // The server gives the price only while a streak can be resumed, and the
    // back office may change it: no number of the app's own.
    expect(find.text('The day after only'), findsOneWidget);
    // The movements name the pieces the server gives.
    expect(find.text('Ode à la joie, 94%'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('+8'), findsOneWidget);
    expect(find.text('Streak resumed'), findsOneWidget);
    expect(find.text('−30'), findsOneWidget);
  });

  testWidgets('a phone keeps the scale and the movements', (tester) async {
    await pumpProfilePage(tester, const PointsScreen(), size: drawnPhone);
    expect(find.text('140'), findsOneWidget);
    expect(find.text('A hard piece earns more.'), findsOneWidget);
    expect(find.text('What they are for'), findsNothing);
    expect(find.text('Latest movements'), findsOneWidget);
  });

  testWidgets('a narrow window stacks the blocks', (tester) async {
    await pumpProfilePage(
      tester,
      const PointsScreen(),
      size: const Size(640, 1600),
    );
    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(find.text('140')).dy,
      lessThan(tester.getTopLeft(find.text('How to earn some')).dy),
    );
  });

  testWidgets('a server without titles gets the plain words', (tester) async {
    await pumpProfilePage(
      tester,
      const PointsScreen(),
      overrides: profileOverrides(
        locale: _en,
        rewards: FakeRewardsService(
          drawnRewards(
            recent: [
              for (final move in drawnMovements)
                RewardActivityView(
                  kind: move.kind,
                  amount: move.amount,
                  createdAt: move.createdAt,
                  rewardKey: move.rewardKey,
                ),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Piece played'), findsOneWidget);
    expect(find.text('Passage practised'), findsOneWidget);
    expect(find.text('Score rated'), findsOneWidget);
  });

  testWidgets('an unlocked sound is named, and the price is the server’s', (
    tester,
  ) async {
    await pumpProfilePage(
      tester,
      const PointsScreen(),
      overrides: profileOverrides(
        locale: _en,
        streak: FakeStreakService(drawnStoppedStreak.copyWith(recoverCost: 45)),
        rewards: FakeRewardsService(
          drawnRewards(
            recent: [
              RewardActivityView(
                kind: 'redeem',
                amount: -50,
                createdAt: DateTime(2026, 12, 9),
                rewardKey: 'sf_grand',
              ),
            ],
          ),
          shop: const [
            RewardShopItemView(
              key: 'sf_grand',
              label: 'Grand piano',
              instrument: 'piano',
              license: 'CC0-1.0',
              attribution: '',
              pointCost: 50,
              redeemable: true,
              owned: true,
            ),
          ],
        ),
      ),
    );
    expect(find.text('Grand piano unlocked'), findsOneWidget);
    expect(find.text('45 points, the day after only'), findsOneWidget);
  });

  testWidgets('no movement says how to get the first points', (tester) async {
    await pumpProfilePage(
      tester,
      const PointsScreen(),
      overrides: profileOverrides(
        locale: _en,
        rewards: FakeRewardsService(
          drawnRewards(balance: 0, lifetime: 0, recent: const []),
        ),
      ),
    );
    expect(find.byKey(const Key('points-empty')), findsOneWidget);
  });

  testWidgets('a failed read can be tried again', (tester) async {
    final service = FakeRewardsService(null);
    await pumpProfilePage(
      tester,
      const PointsScreen(),
      overrides: profileOverrides(locale: _en, rewards: service),
    );
    expect(find.text('140'), findsNothing);
    service.rewards = drawnRewards();
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('140'), findsOneWidget);
  });
}
