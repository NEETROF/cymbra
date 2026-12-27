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
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:music/services/curator_rewards_service.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/widgets/curator_chip.dart';

import '../support/localized.dart';
import '../support/prefs_fakes.dart';
import 'curator_rewards_screens_test.mocks.dart';

@GenerateNiceMocks([MockSpec<CuratorRewardsService>()])
CuratorRewardsView _rewards({List<RewardActivityView> recent = const []}) =>
    CuratorRewardsView(
      lifetimePoints: 200,
      spendableBalance: 200,
      level: 2,
      levelFloor: 150,
      nextLevelAt: 350,
      totalRatings: 12,
      coverageContribution: 7,
      alignmentRate: 0.75,
      badges: const [
        CuratorBadgeView(
          key: 'first_note',
          metric: 'rating_count',
          threshold: 1,
          earned: true,
        ),
        CuratorBadgeView(
          key: 'curator_2',
          metric: 'rating_count',
          threshold: 100,
          earned: false,
        ),
      ],
      recent: recent,
    );

List<Override> _overrides(CuratorRewardsService service) => [
  curatorRewardsServiceProvider.overrideWithValue(service),
  preferencesServiceProvider.overrideWithValue(FakePreferencesService()),
];

void main() {
  testWidgets('curator standing pill shows the level/points', (tester) async {
    final service = MockCuratorRewardsService();
    when(service.getRewards()).thenAnswer((_) async => _rewards());
    await tester.pumpWidget(
      ProviderScope(
        overrides: _overrides(service),
        child: localizedApp(
          const Scaffold(body: Center(child: CuratorStandingPill())),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('curator-chip')), findsOneWidget);
    // The pill carries the level (2) and lifetime points (200).
    expect(find.textContaining('2'), findsWidgets);
    expect(find.textContaining('200'), findsWidgets);
  });
}
