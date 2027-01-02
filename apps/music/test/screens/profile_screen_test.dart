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

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/screens/badges_screen.dart';
import 'package:music/screens/points_screen.dart';
import 'package:music/screens/profile_screen.dart';
import 'package:music/screens/settings/account_dialogs.dart';
import 'package:music/screens/settings_screen.dart';
import 'package:music/services/account_service.dart';
import 'package:music/services/auth_service.dart';
import 'package:music/services/achievements_service.dart';
import 'package:music/services/connectivity_service.dart';
import 'package:music/services/curator_rewards_service.dart';
import 'package:music/services/global_leaderboard_service.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/services/profile_service.dart';
import 'package:music/services/streak_service.dart';
import 'package:music/state/play_activity.dart';
import 'package:music/state/play_activity_notifier.dart';
import 'package:music/state/profile_notifier.dart';
import 'package:music/services/grpc_client.dart';
import 'package:music/services/oidc_token_source.dart';
import 'package:music/services/token_store.dart';
import 'package:music/state/session_notifier.dart';
import 'package:music/state/sync_line.dart';
import 'package:music/state/session_state.dart';
import 'package:music/widgets/global_standing_section.dart';
import 'package:music/widgets/play_heatmap.dart';
import 'package:music/widgets/section_retry.dart';

import '../support/auth_fakes.dart';
import '../support/global_leaderboard_fakes.dart';
import '../support/localized.dart';
import '../support/music_data_fakes.dart';
import '../support/prefs_fakes.dart';
import '../support/profile_fixture.dart';
import '../support/profile_scope.dart';

PlayActivity _activity() => PlayActivity(
  days: [DayActivity(day: DateTime(2024, 6, 13), count: 3, avgSyncPct: 84)],
  totalSessions: 5,
);

/// The own-profile now embeds the curator-rewards section; this fake seam lets the
/// profile tests resolve it without a live backend (returns an empty standing).
class _FakeCuratorRewards implements CuratorRewardsService {
  @override
  Future<CuratorRewardsView> getRewards() async => const CuratorRewardsView(
    lifetimePoints: 0,
    spendableBalance: 0,
    level: 1,
    levelFloor: 0,
    nextLevelAt: 50,
    totalRatings: 0,
    coverageContribution: 0,
    alignmentRate: 0,
    badges: [],
    recent: [],
  );

  @override
  Future<List<RewardShopItemView>> listShop() async => const [];

  @override
  Future<RedeemResultView> redeem(String rewardKey) async =>
      const RedeemResultView(owned: true, newBalance: 0);
}

/// The own-profile also embeds the Achievements section (change: add-achievement-
/// badges). An empty registry keeps these tests off the real gRPC channel while
/// still rendering the section (which then draws no family).
class _FakeAchievements implements AchievementsService {
  @override
  Future<List<AchievementBadgeView>> getAchievements() async => const [];
}

class _FakeProfile implements ProfileService {
  final asked = <(String, DateTime?)>[];

  @override
  Future<PlayerProfile> getPlayerProfile(String userId) async => drawnProfile;

  @override
  Future<String> setProfileVisibility(
    String visibility, {
    DateTime? dateOfBirth,
  }) async {
    asked.add((visibility, dateOfBirth));
    return visibility;
  }
}

/// Wrap [child] in a root [ProviderContainer] (via [UncontrolledProviderScope]),
/// the repo's widget-test convention — overriding on a root container avoids the
/// `scoped_providers_should_specify_dependencies` lint that a nested
/// `ProviderScope(overrides:)` would trip.
Widget _scope(List<Override> overrides, Widget child) {
  final container = ProviderContainer(
    overrides: [
      ...overrides,
      unsentCountProvider.overrideWithValue(0),
      connectivityServiceProvider.overrideWithValue(const SteadyNetwork()),
    ],
  );
  addTearDown(container.dispose);
  return UncontrolledProviderScope(container: container, child: child);
}

Widget _harness({
  required String targetId,
  required PlayerProfile profile,
  String? currentUserId,
  String? screenUserId,
}) => _scope([
  currentUserIdProvider.overrideWithValue(currentUserId),
  playerProfileProvider(targetId).overrideWith((ref) async => profile),
  playActivityProvider(targetId).overrideWith((ref) async => _activity()),
  // The own-profile embeds the curator-rewards section (change: add-curation-
  // rewards); feed it a fake seam so the section resolves without a backend.
  curatorRewardsServiceProvider.overrideWithValue(_FakeCuratorRewards()),
  achievementsServiceProvider.overrideWithValue(_FakeAchievements()),
  // The own-profile also embeds the global standing (change: add-global-
  // leaderboard); a fake seam keeps the test off the real gRPC channel.
  globalLeaderboardServiceProvider.overrideWithValue(
    FakeGlobalLeaderboardService(),
  ),
  preferencesServiceProvider.overrideWithValue(FakePreferencesService()),
], localizedApp(ProfileScreen(userId: screenUserId)));

void main() {
  testWidgets('another player\'s profile shows only public fields', (
    tester,
  ) async {
    await tester.pumpWidget(
      _harness(
        targetId: 'other',
        screenUserId: 'other',
        currentUserId: 'me',
        profile: const PlayerProfile(
          userId: 'other',
          handle: 'bob',
          displayName: null,
          visibility: 'public',
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Public fields: handle + heatmap + songs-played total.
    expect(find.text('@bob'), findsOneWidget);
    expect(find.byType(PlayHeatmap), findsOneWidget);
    expect(find.textContaining('5 pieces played'), findsOneWidget);
    // Nothing of the owner: no streak, no points, no badges, no settings.
    expect(find.byKey(const Key('profile-streak')), findsNothing);
    expect(find.byKey(const Key('profile-points')), findsNothing);
    expect(find.byKey(const Key('profile-badges')), findsNothing);
    expect(find.byKey(const Key('profile-settings')), findsNothing);
    // The visibility control is owner-only — never shown for another player.
    expect(find.byKey(const Key('profile-visibility')), findsNothing);
  });

  testWidgets('own profile shows the visibility control', (tester) async {
    await tester.pumpWidget(
      _harness(
        targetId: 'me',
        screenUserId: null, // null = self
        currentUserId: 'me',
        profile: const PlayerProfile(
          userId: 'me',
          handle: 'me',
          displayName: null,
          visibility: 'private',
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The compact visibility toggle sits in the header (right of the pseudo); a
    // private profile shows the "Private" state.
    expect(find.byKey(const Key('profile-visibility')), findsOneWidget);
    expect(find.text('Private profile'), findsOneWidget);
  });

  testWidgets('the gear opens the settings, which lead back to the profile', (
    tester,
  ) async {
    await pumpProfilePage(tester, const ProfileScreen());
    await tester.tap(find.byKey(const Key('profile-settings')));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    await tester.tap(find.byKey(const Key('page-back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile-visibility')), findsOneWidget);
  });

  testWidgets('an unavailable (private/ineligible) profile is refused', (
    tester,
  ) async {
    await tester.pumpWidget(
      _scope([
        currentUserIdProvider.overrideWithValue('me'),
        // Server fail-closed: reading another player's private profile errors.
        playerProfileProvider(
          'other',
        ).overrideWith((ref) async => throw Exception('not found')),
      ], localizedApp(const ProfileScreen(userId: 'other'))),
    );
    await tester.pumpAndSettle();

    expect(find.text("This profile isn't available."), findsOneWidget);
    expect(find.byType(PlayHeatmap), findsNothing);
  });

  group('going public', () {
    Future<_FakeProfile> pump(WidgetTester tester, _FakeProfile service) async {
      await pumpProfilePage(
        tester,
        const ProfileScreen(),
        overrides: [
          ...profileOverrides(locale: const Locale('en')),
          profileServiceProvider.overrideWithValue(service),
        ],
      );
      await tester.tap(find.byKey(const Key('profile-visibility')));
      await tester.pumpAndSettle();
      return service;
    }

    testWidgets('asks nothing when the server already knows the age', (
      tester,
    ) async {
      final service = await pump(tester, _FakeProfile());
      expect(find.byType(BirthDateDialog), findsNothing);
      expect(service.asked, [('public', null)]);
    });

    testWidgets('asks for the date of birth when the server wants it, once', (
      tester,
    ) async {
      final service = await pump(tester, _TooYoungProfile());
      expect(find.byType(BirthDateDialog), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      for (final (key, value) in [
        ('birth-day', '3'),
        ('birth-month', 'March'),
        ('birth-year', '2000'),
      ]) {
        await tester.tap(find.byKey(Key(key)));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text(value).last);
        await tester.tap(find.text(value).last);
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byKey(const Key('birth-continue')));
      await tester.pumpAndSettle();
      expect(service.asked, [
        ('public', null),
        ('public', DateTime(2000, 3, 3)),
      ]);
      // Refused again: told, not asked again.
      expect(find.byType(BirthDateDialog), findsNothing);
      expect(find.byType(SnackBar), findsOneWidget);
    });

    testWidgets('giving up the date leaves the profile private', (
      tester,
    ) async {
      final service = await pump(tester, _TooYoungProfile());
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(service.asked, [('public', null)]);
      expect(find.text('Private profile'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
    });
  });

  group('as drawn', () {
    testWidgets('a large screen shows the streak, points and badges', (
      tester,
    ) async {
      await pumpProfilePage(tester, const ProfileScreen());
      expect(find.text('Camille'), findsOneWidget);
      expect(find.text('5'), findsOneWidget);
      expect(find.text('Your record: 9 days'), findsOneWidget);
      expect(find.text('63 pieces played'), findsOneWidget);
      expect(find.text('31 days of playing'), findsOneWidget);
      expect(find.text('14 different pieces'), findsOneWidget);
      expect(find.text('Level 3'), findsOneWidget);
      expect(find.text('140 points'), findsOneWidget);
      expect(find.byType(GlobalStandingSection), findsOneWidget);
      for (final id in ['regular', 'virtuoso', 'contender']) {
        expect(find.byKey(Key('next-badge-$id')), findsOneWidget);
      }
      expect(find.text('Student I'), findsOneWidget);
    });

    testWidgets('a phone shows the rank in the totals', (tester) async {
      await pumpProfilePage(tester, const ProfileScreen(), size: drawnPhone);
      expect(find.text('#34 this season'), findsOneWidget);
      expect(find.text('My 7 badges'), findsOneWidget);
      expect(find.byKey(const Key('next-badge-regular')), findsOneWidget);
    });

    for (final size in [const Size(400, 900), const Size(820, 1100)]) {
      testWidgets('a window ${size.width} wide stacks everything', (
        tester,
      ) async {
        await pumpProfilePage(tester, const ProfileScreen(), size: size);
        expect(tester.takeException(), isNull);
        expect(find.text('Level 3'), findsOneWidget);
      });
    }

    testWidgets('each block leads to its page', (tester) async {
      await pumpProfilePage(tester, const ProfileScreen());
      Future<void> leads(String key, Finder page) async {
        await tester.tap(find.byKey(Key(key)));
        await tester.pumpAndSettle();
        expect(page, findsOneWidget);
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await tester.pumpAndSettle();
      }

      await leads('profile-streak', find.byKey(const Key('streak-sheet')));
      await leads('profile-points', find.byType(PointsScreen));
      await leads('profile-badges', find.byType(BadgesScreen));
    });

    testWidgets('a block that fails leaves the others, and can be retried', (
      tester,
    ) async {
      final rewards = FakeRewardsService(null);
      final badges = FakeAchievementsService(null);
      await pumpProfilePage(
        tester,
        const ProfileScreen(),
        overrides: profileOverrides(
          locale: const Locale('en'),
          rewards: rewards,
          achievements: badges,
        ),
      );
      expect(find.text('5'), findsOneWidget);
      expect(find.byType(SectionRetry), findsNWidgets(2));
      rewards.rewards = drawnRewards();
      badges.badges = drawnBadges();
      for (var i = 0; i < 2; i++) {
        final retry = find.descendant(
          of: find.byType(SectionRetry).first,
          matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
        );
        await tester.ensureVisible(retry);
        await tester.tap(retry);
        await tester.pumpAndSettle();
      }
      expect(find.byType(SectionRetry), findsNothing);
      expect(find.text('Level 3'), findsOneWidget);
    });

    testWidgets('one’s own profile that fails keeps the gear and a retry', (
      tester,
    ) async {
      var offline = true;
      await pumpProfilePage(
        tester,
        const ProfileScreen(),
        overrides: [
          ...profileOverrides(locale: const Locale('en')),
          playerProfileProvider('me').overrideWith(
            (ref) async => offline ? throw Exception('offline') : drawnProfile,
          ),
        ],
      );
      expect(find.text('Your profile could not be loaded.'), findsOneWidget);
      expect(find.text("This profile isn't available."), findsNothing);
      expect(find.byKey(const Key('profile-settings')), findsOneWidget);

      offline = false;
      await tester.tap(find.byKey(const Key('profile-retry')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('profile-retry')), findsNothing);
      expect(find.byKey(const Key('profile-streak')), findsOneWidget);
    });

    testWidgets('on a large screen, only a page opened over another has an '
        'arrow back', (tester) async {
      await pumpProfilePage(tester, const SizedBox.shrink());
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      // An area of the menu: the home is under it, yet one does not go back.
      unawaited(navigator.push(_AreaRoute(const ProfileScreen())));
      await tester.pumpAndSettle();
      expect(navigator.canPop(), isTrue);
      expect(find.byKey(const Key('page-back')), findsNothing);

      unawaited(
        navigator.push(
          MaterialPageRoute<void>(builder: (_) => const ProfileScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('page-back')), findsOneWidget);
    });

    testWidgets('on a phone, the arrow is there once, also over another page', (
      tester,
    ) async {
      await pumpProfilePage(
        tester,
        const ProfileScreen(),
        size: drawnPhone,
        overrides: [
          ...profileOverrides(locale: const Locale('en')),
          playerProfileProvider('other').overrideWith(
            (ref) async => const PlayerProfile(
              userId: 'other',
              handle: 'bob',
              displayName: null,
              visibility: 'public',
            ),
          ),
          playActivityProvider(
            'other',
          ).overrideWith((ref) async => _activity()),
        ],
      );
      final back = find.byKey(const Key('page-back'));
      expect(find.byTooltip('Back to home'), findsOneWidget);
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      for (final id in [null, 'other']) {
        unawaited(
          navigator.push(
            MaterialPageRoute<void>(builder: (_) => ProfileScreen(userId: id)),
          ),
        );
        await tester.pumpAndSettle();
        expect(back, findsOneWidget);
        expect(find.byTooltip('Back'), findsOneWidget);
        await tester.tap(back);
        await tester.pumpAndSettle();
        expect(find.byTooltip('Back to home'), findsOneWidget);
      }
      // Another player's, as an area, has nothing to go back to.
      unawaited(
        navigator.push(_AreaRoute(const ProfileScreen(userId: 'other'))),
      );
      await tester.pumpAndSettle();
      expect(back, findsNothing);
    });

    for (final size in const [Size(820, 440), Size(589, 375)]) {
      for (final scale in [1.0, 1.3]) {
        testWidgets('the header of a phone ${size.width} wide holds, text at '
            '$scale', (tester) async {
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          // Whether each name fits, by the width of the page.
          final names = {
            'mickyoun': true,
            'Marie-Christine': size.width < 600 || scale == 1,
            'Maximilien de La Tour-Maubourg de Beaumont-Laval': false,
          };
          for (final locale in AppLocalizations.supportedLocales) {
            for (final visibility in ['private', 'public']) {
              for (final MapEntry(key: name, value: whole) in names.entries) {
                tester.view.padding = FakeViewPadding(
                  right: size.width > 600 ? 62 : 0,
                );
                await pumpProfilePage(
                  tester,
                  const ProfileScreen(),
                  size: size,
                  locale: locale,
                  overrides: profileOverrides(
                    locale: locale,
                    profile: PlayerProfile(
                      userId: 'me',
                      handle: name.toLowerCase(),
                      displayName: name,
                      visibility: visibility,
                    ),
                  ),
                );
                final reason = '$locale $visibility $name';
                expect(tester.takeException(), isNull, reason: reason);
                final [back, picture, text, circle, gear] = [
                  find.byKey(const Key('page-back')),
                  find.byType(CircleAvatar),
                  find.text(name),
                  find.byKey(const Key('profile-visibility')),
                  find.byIcon(Icons.settings),
                ].map(tester.getRect).toList();
                // The circle, without the room it keeps for the finger.
                final lock = circle.deflate(2);
                final right = size.width - (size.width > 600 ? 424 : 0);
                expect(back.size, const Size.square(44), reason: reason);
                expect(back.left, 6, reason: reason);
                expect(picture.left, 52, reason: reason);
                expect(text.left, 106, reason: reason);
                expect(lock.size, const Size.square(44), reason: reason);
                // The gear is drawn 44 wide around its sign.
                expect(gear.center.dx, right - 32, reason: reason);
                expect(gear.center.dx - 22 - lock.right, 8, reason: reason);
                expect(text.right, lessThanOrEqualTo(lock.left - 8));
                expect(
                  tester
                      .renderObject<RenderParagraph>(find.text(name))
                      .didExceedMaxLines,
                  !whole,
                  reason: reason,
                );
                await tester.pumpWidget(const SizedBox());
              }
            }
          }
        });
      }
    }

    for (final size in const [drawnPhone, Size(667, 375)]) {
      testWidgets('on a phone ${size.width} wide, the lock changes nothing: it '
          'opens the choice, and follows it', (tester) async {
        final service = _KeptProfile();
        await pumpProfilePage(
          tester,
          const ProfileScreen(),
          size: size,
          overrides: [
            ...profileOverrides(locale: const Locale('en')),
            profileServiceProvider.overrideWithValue(service),
            playerProfileProvider(
              'me',
            ).overrideWith((ref) => service.getPlayerProfile('me')),
            sessionNotifierProvider.overrideWith(_SignedIn.new),
          ],
        );
        final button = find.byKey(const Key('profile-visibility'));
        final choice = find.byKey(const Key('settings-public-profile'));
        Future<void> tap(Finder finder) async {
          await tester.ensureVisible(finder);
          await tester.tap(finder);
          await tester.pumpAndSettle();
        }

        Future<void> pick(String key, String value) async {
          await tap(find.byKey(Key(key)));
          await tap(find.text(value).last);
        }

        void shows(IconData icon, String label) {
          expect(
            find.descendant(of: button, matching: find.byIcon(icon)),
            findsOneWidget,
          );
          expect(
            tester.getSemantics(find.byTooltip(label)).tooltip,
            label,
            reason: 'read aloud',
          );
        }

        shows(Icons.lock, 'Private profile, Change who sees your profile');
        await tap(button);
        expect(find.byType(SettingsScreen), findsOneWidget);
        expect(choice, findsOneWidget);
        expect(service.asked, isEmpty);

        // The server wants the age first.
        await tap(choice);
        expect(find.byType(BirthDateDialog), findsOneWidget);
        await pick('birth-day', '3');
        await pick('birth-month', 'March');
        await pick('birth-year', '2000');
        await tap(find.byKey(const Key('birth-continue')));
        expect(find.byType(BirthDateDialog), findsNothing);
        expect(service.asked, [
          ('public', null),
          ('public', DateTime(2000, 3, 3)),
        ]);
        expect(tester.takeException(), isNull);

        await tap(find.byKey(const Key('page-back')));
        expect(find.byType(SettingsScreen), findsNothing);
        shows(Icons.public, 'Public profile, Change who sees your profile');

        // And back to private, from the same place.
        service.asked.clear();
        await tap(button);
        expect(service.asked, isEmpty);
        await tap(choice);
        await tap(find.byKey(const Key('page-back')));
        shows(Icons.lock, 'Private profile, Change who sees your profile');

        // The gear still opens the first group.
        await tap(find.byKey(const Key('profile-settings')));
        expect(choice, findsNothing);
        expect(find.byKey(const Key('settings-theme')), findsOneWidget);
      });
    }

    testWidgets('a public profile goes private at once', (tester) async {
      final service = _FakeProfile();
      await pumpProfilePage(
        tester,
        const ProfileScreen(),
        overrides: [
          ...profileOverrides(
            locale: const Locale('en'),
            profile: const PlayerProfile(
              userId: 'me',
              handle: 'camille',
              displayName: 'Camille',
              visibility: 'public',
            ),
          ),
          profileServiceProvider.overrideWithValue(service),
        ],
      );
      expect(find.text('Public profile'), findsOneWidget);
      await tester.tap(find.byKey(const Key('profile-visibility')));
      await tester.pumpAndSettle();
      expect(find.byType(BirthDateDialog), findsNothing);
      expect(service.asked, [('private', null)]);
    });
  });

  group('unresolved own identity (change: fix-session-account-retry)', () {
    /// Drives the REAL [SessionNotifier] into the degraded state (a transient
    /// `GetAccount` failure at launch) rather than stubbing `currentUserId`, so
    /// the test exercises the actual wiring the user hit.
    ProviderContainer degradedContainer(FakeAccountService acct) {
      final container = ProviderContainer(
        overrides: [
          unsentCountProvider.overrideWithValue(0),
          connectivityServiceProvider.overrideWithValue(const SteadyNetwork()),
          tokenStoreProvider.overrideWithValue(
            FakeTokenStore(
              tokens: const StoredTokens(accessToken: 'a', refreshToken: 'r'),
            ),
          ),
          streakServiceProvider.overrideWithValue(
            FakeStreakService(StreakView.none),
          ),
          accountServiceProvider.overrideWithValue(acct),
          authServiceProvider.overrideWithValue(FakeAuthService()),
          oidcTokenSourceProvider.overrideWithValue(FakeOidcTokenSource()),
          playerProfileProvider('me').overrideWith(
            (ref) async => const PlayerProfile(
              userId: 'me',
              handle: 'me',
              displayName: null,
              visibility: 'private',
            ),
          ),
          playActivityProvider('me').overrideWith((ref) async => _activity()),
          curatorRewardsServiceProvider.overrideWithValue(
            _FakeCuratorRewards(),
          ),
          achievementsServiceProvider.overrideWithValue(_FakeAchievements()),
          globalLeaderboardServiceProvider.overrideWithValue(
            FakeGlobalLeaderboardService(),
          ),
          preferencesServiceProvider.overrideWithValue(
            FakePreferencesService(),
          ),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    testWidgets('offers a retry instead of claiming the profile is missing', (
      tester,
    ) async {
      final acct = FakeAccountService(
        account: const Account(userId: 'me', version: 1, handle: 'me'),
      )..getErrors.add(const AuthException(AuthError.unavailable, 'offline'));
      final container = degradedContainer(acct);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: localizedApp(const ProfileScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(container.read(currentUserIdProvider), isNull);
      expect(
        find.byKey(const Key('profile-retry')),
        findsOneWidget,
        reason: 'the session is live — this is recoverable, not a dead profile',
      );
      expect(
        find.text("This profile isn't available."),
        findsNothing,
        reason: 'that would be a false statement about the account',
      );

      // The scheduled backoff attempt is not what this test is about (the
      // notifier tests own it); stop it so no timer outlives the widget test.
      container.read(sessionNotifierProvider.notifier).onBackground();
    });

    testWidgets('tapping retry resolves the account and shows the profile', (
      tester,
    ) async {
      final acct = FakeAccountService(
        account: const Account(userId: 'me', version: 1, handle: 'me'),
      )..getErrors.add(const AuthException(AuthError.unavailable, 'offline'));
      final container = degradedContainer(acct);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: localizedApp(const ProfileScreen()),
        ),
      );
      await tester.pumpAndSettle();
      container.read(sessionNotifierProvider.notifier).onBackground();

      await tester.tap(find.byKey(const Key('profile-retry')));
      await tester.pumpAndSettle();

      expect(container.read(currentUserIdProvider), 'me');
      expect(find.byKey(const Key('profile-retry')), findsNothing);
      expect(find.text('@me'), findsOneWidget);
    });

    testWidgets("another player's unavailable profile keeps its message", (
      tester,
    ) async {
      final container = ProviderContainer(
        overrides: [
          unsentCountProvider.overrideWithValue(0),
          connectivityServiceProvider.overrideWithValue(const SteadyNetwork()),
          currentUserIdProvider.overrideWithValue('me'),
          // Fail-closed on the server: a private/ineligible target reads as an
          // error, which is a genuinely unavailable profile.
          playerProfileProvider('other').overrideWith(
            (ref) async => throw const AuthException(AuthError.notFound),
          ),
          playActivityProvider(
            'other',
          ).overrideWith((ref) async => _activity()),
          curatorRewardsServiceProvider.overrideWithValue(
            _FakeCuratorRewards(),
          ),
          achievementsServiceProvider.overrideWithValue(_FakeAchievements()),
          globalLeaderboardServiceProvider.overrideWithValue(
            FakeGlobalLeaderboardService(),
          ),
          preferencesServiceProvider.overrideWithValue(
            FakePreferencesService(),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: localizedApp(const ProfileScreen(userId: 'other')),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text("This profile isn't available."), findsOneWidget);
      expect(find.byKey(const Key('profile-retry')), findsNothing);
    });
  });

  for (final size in const [drawnDesktop, Size(744, 1133), drawnPhone]) {
    testWidgets('what is still to send, sent with a tap, at $size', (
      tester,
    ) async {
      var sent = 0;
      await pumpProfilePage(
        tester,
        const ProfileScreen(),
        size: size,
        overrides: [
          ...profileOverrides(locale: const Locale('en')),
          syncLineProvider.overrideWith(() => _WaitingLine(() => sent++)),
        ],
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('3 items to sync'));
      await tester.pump();
      expect(sent, 1);
      expect(find.text('Syncing…'), findsOneWidget);
    });
  }
}

/// Keeps what it is told, once it knows the age.
class _KeptProfile extends _FakeProfile {
  String _visibility = 'private';

  @override
  Future<PlayerProfile> getPlayerProfile(String userId) async => PlayerProfile(
    userId: userId,
    handle: 'camille',
    displayName: 'Camille',
    visibility: _visibility,
  );

  @override
  Future<String> setProfileVisibility(
    String visibility, {
    DateTime? dateOfBirth,
  }) async {
    asked.add((visibility, dateOfBirth));
    if (visibility == 'public' && dateOfBirth == null) {
      throw const AuthException(AuthError.failedPrecondition);
    }
    return _visibility = visibility;
  }
}

class _SignedIn extends SessionNotifier {
  @override
  SessionState build() => const SessionState.authenticated(
    account: Account(userId: 'me', version: 1),
  );
}

/// The server refuses a player whose age it does not know.
class _TooYoungProfile extends _FakeProfile {
  @override
  Future<String> setProfileVisibility(
    String visibility, {
    DateTime? dateOfBirth,
  }) async {
    asked.add((visibility, dateOfBirth));
    throw const AuthException(AuthError.failedPrecondition);
  }
}

/// Opens at once and shows no arrow, like the areas of `AppShell`.
class _AreaRoute extends PageRouteBuilder<void> {
  _AreaRoute(Widget page) : super(pageBuilder: (_, _, _) => page);

  @override
  bool get impliesAppBarDismissal => false;
}

class _WaitingLine extends SyncLine {
  _WaitingLine(this._onSend);
  final void Function() _onSend;

  @override
  SyncLineState build() => (phase: SyncPhase.waiting, count: 3);

  @override
  Future<void> sendNow() async {
    _onSend();
    state = (phase: SyncPhase.sending, count: 3);
  }
}
