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
import 'package:music/services/achievements_service.dart';
import 'package:music/services/connectivity_service.dart';
import 'package:music/services/curator_rewards_service.dart';
import 'package:music/services/global_leaderboard_service.dart';
import 'package:music/services/music_data_service.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/services/profile_service.dart';
import 'package:music/services/streak_service.dart';
import 'package:music/state/app_locale.dart';
import 'package:music/state/app_theme_choice.dart';
import 'package:music/state/global_leaderboard.dart';
import 'package:music/state/instrument_context.dart';
import 'package:music/state/kept_profile_store.dart';
import 'package:music/state/leaderboard.dart';
import 'package:music/state/now_provider.dart';
import 'package:music/state/play_activity.dart';
import 'package:music/state/play_activity_notifier.dart';
import 'package:music/state/play_sync_notifier.dart';
import 'package:music/state/profile_notifier.dart';
import 'package:music/state/session_notifier.dart';
import 'package:music/state/sync_line.dart';

import 'global_leaderboard_fakes.dart';
import 'localized.dart';
import 'music_data_fakes.dart';
import 'prefs_fakes.dart';
import 'profile_fixture.dart';

/// Stateful stubs (they count what is asked and move from one answer to the
/// next), hence fakes rather than generated mocks.
class FakeStreakService implements StreakService {
  FakeStreakService(this.streak, {this.recovered});

  StreakView streak;

  /// The standing after a recovery; null refuses it.
  final StreakView? recovered;
  int recoveries = 0;

  @override
  Future<StreakView> getStreak() async => streak;

  @override
  Future<StreakRecoveryView> recover() async {
    recoveries++;
    final next = recovered;
    if (next == null) throw Exception('refused');
    streak = next;
    return StreakRecoveryView(streak: next, newBalance: 110);
  }
}

class FakeRewardsService implements CuratorRewardsService {
  FakeRewardsService(this.rewards, {this.shop = const []});

  /// Null fails the read.
  CuratorRewardsView? rewards;
  final List<RewardShopItemView> shop;

  @override
  Future<CuratorRewardsView> getRewards() async =>
      rewards ?? (throw Exception('offline'));

  @override
  Future<List<RewardShopItemView>> listShop() async => shop;

  @override
  Future<RedeemResultView> redeem(String rewardKey) async =>
      const RedeemResultView(owned: true, newBalance: 0);
}

class FakeAchievementsService implements AchievementsService {
  FakeAchievementsService(this.badges);

  /// Null fails the read.
  List<AchievementBadgeView>? badges;

  @override
  Future<List<AchievementBadgeView>> getAchievements() async =>
      badges ?? (throw Exception('offline'));
}

/// Nothing waits to be sent, and no network is watched.
class _IdlePlaySync extends PlaySyncNotifier {
  @override
  int build() => 0;
}

class _FixedLocale extends AppLocale {
  _FixedLocale(this._locale);
  final Locale _locale;

  @override
  Locale build() => _locale;
}

/// Everything the profile, the streak window, the badges and the points read,
/// with the player of the drawings by default.
List<Override> profileOverrides({
  PlayerProfile profile = drawnProfile,
  ConnectivityService connectivity = const SteadyNetwork(),
  FakeStreakService? streak,
  FakeRewardsService? rewards,
  FakeAchievementsService? achievements,
  PlayActivity? activity,
  FakePreferencesService? preferences,
  AppThemeChoice theme = AppThemeChoice.dark,
  bool online = true,
  Locale locale = const Locale('fr'),

  /// Leaves the profile, its activity and the count of what waits to the test.
  bool bare = false,
}) => [
  appLocaleProvider.overrideWith(() => _FixedLocale(locale)),
  playSyncNotifierProvider.overrideWith(_IdlePlaySync.new),
  // Its own tests count; here nothing waits.
  if (!bare) unsentCountProvider.overrideWithValue(0),
  nowFnProvider.overrideWithValue(() => drawnNow),
  currentUserIdProvider.overrideWithValue('me'),
  canUseOnlineServicesProvider.overrideWithValue(online),
  if (!bare) ...[
    playerProfileProvider('me').overrideWith((ref) async => profile),
    playActivityProvider(
      'me',
    ).overrideWith((ref) async => activity ?? drawnActivity()),
  ],
  streakServiceProvider.overrideWithValue(
    streak ?? FakeStreakService(drawnStreak),
  ),
  curatorRewardsServiceProvider.overrideWithValue(
    rewards ?? FakeRewardsService(drawnRewards()),
  ),
  achievementsServiceProvider.overrideWithValue(
    achievements ?? FakeAchievementsService(drawnBadges()),
  ),
  globalLeaderboardServiceProvider.overrideWithValue(
    FakeGlobalLeaderboardService(
      boards: {
        FakeGlobalLeaderboardService.key(
          LeaderboardMode.tempo,
          '',
        ): GlobalLeaderboard(
          seasonId: 's',
          entries: const [],
          total: 212,
          own: globalEntry(rank: 34, userId: 'me'),
        ),
      },
    ),
  ),
  connectivityServiceProvider.overrideWithValue(connectivity),
  musicDataServiceProvider.overrideWithValue(FakeMusicDataService()),
  preferencesServiceProvider.overrideWithValue(
    preferences ??
        FakePreferencesService({
          AppThemeChoiceNotifier.prefsKey: theme.name,
          'achievements_seen':
              '${DateTime(2026, 12, 1).millisecondsSinceEpoch}',
        }),
  ),
];

/// The sizes of the drawings.
const drawnPhone = Size(956, 440);
const drawnDesktop = Size(1440, 900);

/// Shows [page], in English unless asked, in a window of [size].
Future<ProviderContainer> pumpProfilePage(
  WidgetTester tester,
  Widget page, {
  List<Override>? overrides,
  Size size = drawnDesktop,
  Locale locale = const Locale('en'),
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(
    overrides: overrides ?? profileOverrides(locale: locale),
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: localizedApp(page, locale: locale),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

/// The profile of the drawings as the device keeps it.
KeptProfile drawnKept(DateTime at) => KeptProfile(
  savedAt: at,
  profile: drawnProfile,
  activity: drawnActivity(),
  streak: drawnStreak,
  rewards: drawnRewards(),
  badges: drawnBadges(),
  standing: GlobalLeaderboard(
    seasonId: '',
    entries: const [],
    total: 212,
    own: globalEntry(rank: 34, userId: 'me'),
  ),
  instrument: AppInstrument.keyboard,
);
