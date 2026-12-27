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
import 'package:grpc/grpc.dart' show GrpcError;
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:music/components/floating_notices.dart';
import 'package:music/l10n/gen/app_localizations_en.dart';
import 'package:music/screens/account/connected_accounts_screen.dart';
import 'package:music/screens/account/set_password_screen.dart';
import 'package:music/screens/auth/account_menu.dart';
import 'package:music/screens/auth/delete_account_screen.dart';
import 'package:music/screens/auth/forgot_password_screen.dart';
import 'package:music/screens/credits_screen.dart';
import 'package:music/screens/help_screen.dart';
import 'package:music/screens/settings/account_dialogs.dart';
import 'package:music/screens/settings_screen.dart';
import 'package:music/services/app_platform.dart';
import 'package:music/services/auth_service.dart';
import 'package:music/services/legal_links.dart';
import 'package:music/services/music_data_service.dart';
import 'package:music/services/music_local_data.dart';
import 'package:music/services/profile_service.dart';
import 'package:music/state/app_language.dart';
import 'package:music/state/app_locale.dart';
import 'package:music/state/app_theme_choice.dart';
import 'package:music/state/now_provider.dart';
import 'package:music/state/session_notifier.dart';
import 'package:music/state/session_state.dart';
import 'package:music/state/update_notifier.dart';
import 'package:music/state/update_state.dart';
import 'package:music/state/usage_consent.dart';
import 'package:music/widgets/done_pill.dart';

import '../support/auth_fakes.dart';
import '../support/auth_harness.dart';
import '../support/music_data_fakes.dart';
import '../support/settings_harness.dart';
@GenerateNiceMocks([MockSpec<ProfileService>(), MockSpec<MusicLocalData>()])
import 'settings_screen_test.mocks.dart';

final _l10n = AppLocalizationsEn();

FakeAccountService _account(List<dynamic> identities) => FakeAccountService(
  account: fakeAccount(handle: 'bob'),
  identities: [...identities],
);

/// A server that knows the profile as [visibility].
MockProfileService _profile(String visibility) {
  final service = MockProfileService();
  when(service.getPlayerProfile(any)).thenAnswer(
    (_) async => PlayerProfile(
      userId: 'user-1',
      handle: 'bob',
      displayName: null,
      visibility: visibility,
    ),
  );
  return service;
}

class _IdleUpdate extends Update {
  // ignore: avoid_public_notifier_properties
  int checks = 0;

  @override
  UpdateState build() => const UpdateState.idle();

  @override
  Future<void> checkNow() async {
    checks++;
    state = const UpdateState.upToDate();
  }
}

bool _switchOn(WidgetTester tester, String key) => tester
    .widget<Switch>(
      find.descendant(of: find.byKey(Key(key)), matching: find.byType(Switch)),
    )
    .value;

Future<void> _pick(WidgetTester tester, String key, String value) async {
  await tapKey(tester, key);
  // The list is the last thing on screen; the value may be far down.
  final list = find.byType(ListView).last;
  final row = find.descendant(of: list, matching: find.text(value));
  await tester.dragUntilVisible(row, list, const Offset(0, -150));
  await tester.pumpAndSettle();
  await tester.tap(row);
  await tester.pumpAndSettle();
}

void main() {
  group('groups', () {
    for (final (name, size) in [
      ('desktop', desktopSize),
      ('phone', phoneSize),
    ]) {
      testWidgets('signed in, $name: the four groups', (tester) async {
        await pumpAccountPage(tester, const SettingsScreen(), size: size);
        for (final label in [
          _l10n.settingsAppearance,
          _l10n.settingsAccount,
          _l10n.settingsPrivacy,
          _l10n.settingsAbout,
        ]) {
          expect(find.text(label), findsOneWidget, reason: label);
        }
      });

      testWidgets('guest, $name: the look, the about and an invitation', (
        tester,
      ) async {
        await pumpAccountPage(
          tester,
          const SettingsScreen(),
          guest: true,
          size: size,
        );
        expect(find.text(_l10n.settingsAppearance), findsOneWidget);
        expect(find.text(_l10n.settingsAbout), findsOneWidget);
        expect(find.text(_l10n.settingsAccount), findsNothing);
        expect(find.text(_l10n.settingsPrivacy), findsNothing);
        expect(find.byKey(const Key('settings-delete')), findsNothing);
        expect(find.byKey(const Key('settings-signin')), findsOneWidget);
      });
    }

    testWidgets('a narrow window puts the groups in one column', (
      tester,
    ) async {
      await pumpAccountPage(
        tester,
        const SettingsScreen(),
        size: const Size(700, 1000),
      );
      expect(
        tester.getTopLeft(find.text(_l10n.settingsAccount)).dx,
        tester.getTopLeft(find.text(_l10n.settingsAppearance)).dx,
      );
    });

    testWidgets('on a phone, a group is one tap away', (tester) async {
      await pumpAccountPage(tester, const SettingsScreen(), size: phoneSize);
      expect(find.byKey(const Key('settings-theme')), findsOneWidget);
      await tester.tap(find.text(_l10n.settingsAccount));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('settings-theme')), findsNothing);
      expect(find.byKey(const Key('settings-signout')), findsOneWidget);
      expect(find.byKey(const Key('settings-delete')), findsOneWidget);
    });
  });

  // One test per entry of the former account menu: nothing may be lost.
  group('what the account menu offered', () {
    testWidgets('the menu leads to the settings', (tester) async {
      await pumpAccountPage(tester, const Scaffold(body: AccountMenu()));
      await tapKey(tester, 'account-menu');
      await tapKey(tester, 'account-settings');
      expect(find.byType(SettingsScreen), findsOneWidget);
    });

    testWidgets('so does the one of a guest', (tester) async {
      await pumpAccountPage(
        tester,
        const Scaffold(body: AccountMenu()),
        guest: true,
      );
      await tapKey(tester, 'account-settings');
      expect(find.byType(SettingsScreen), findsOneWidget);
    });

    testWidgets('signing in, for a guest', (tester) async {
      await pumpAccountPage(tester, const SettingsScreen(), guest: true);
      await tapKey(tester, 'settings-signin');
      expect(find.byKey(const Key('sign-in-invitation')), findsOneWidget);
    });

    testWidgets('the ways to sign in', (tester) async {
      await pumpAccountPage(
        tester,
        const SettingsScreen(),
        account: _account([linkedGoogle, linkedLocal]),
      );
      expect(find.text('Google, ${_l10n.fieldEmail}'), findsOneWidget);
      await tapKey(tester, 'settings-connections');
      expect(find.byType(ConnectedAccountsScreen), findsOneWidget);
    });

    testWidgets('help', (tester) async {
      await pumpAccountPage(tester, const SettingsScreen());
      await tapKey(tester, 'settings-help');
      expect(find.byType(HelpScreen), findsOneWidget);
    });

    testWidgets('the language', (tester) async {
      final c = await pumpAccountPage(tester, const SettingsScreen());
      await tester.tap(find.text('Español'));
      await tester.pumpAndSettle();
      expect(c.read(appLocaleProvider), AppLanguage.es.locale);
    });

    testWidgets('signing out closes the page', (tester) async {
      final auth = FakeAuthService();
      final c = await pumpAccountPage(
        tester,
        const SettingsScreen(),
        auth: auth,
      );
      await tapKey(tester, 'settings-signout');
      expect(auth.calls, contains('logout:r'));
      expect(c.read(sessionNotifierProvider), isA<SessionUnauthenticated>());
      expect(find.byType(SettingsScreen), findsNothing);
      expect(find.text('first page'), findsOneWidget);
    });

    testWidgets('signing out everywhere, once confirmed', (tester) async {
      final auth = FakeAuthService();
      await pumpAccountPage(tester, const SettingsScreen(), auth: auth);
      await tapKey(tester, 'settings-signout-all');
      expect(find.text(_l10n.signOutEverywhereBody), findsOneWidget);
      expect(auth.calls, isEmpty);
      await tapKey(tester, 'confirm-action');
      expect(auth.calls, contains('revokeAllSessions'));
      expect(find.text('first page'), findsOneWidget);
    });

    testWidgets('signing out everywhere, given up', (tester) async {
      final auth = FakeAuthService();
      await pumpAccountPage(tester, const SettingsScreen(), auth: auth);
      await tapKey(tester, 'settings-signout-all');
      await tester.tap(find.text(_l10n.cancel));
      await tester.pumpAndSettle();
      expect(auth.calls, isEmpty);
      expect(find.byType(SettingsScreen), findsOneWidget);
    });

    testWidgets('signing out everywhere fails: still signed in, and told', (
      tester,
    ) async {
      final auth = FakeAuthService()
        ..revokeAllError = const AuthException(AuthError.unavailable);
      final c = await pumpAccountPage(
        tester,
        const SettingsScreen(),
        auth: auth,
      );
      await tapKey(tester, 'settings-signout-all');
      await tapKey(tester, 'confirm-action');
      expect(find.text(_l10n.signOutEverywhereError), findsOneWidget);
      expect(c.read(sessionNotifierProvider), isA<SessionAuthenticated>());
    });

    testWidgets('deleting the account', (tester) async {
      await pumpAccountPage(tester, const SettingsScreen());
      await tapKey(tester, 'settings-delete');
      expect(find.byType(DeleteAccountDialog), findsOneWidget);
    });

    for (final (language, terms, privacy) in [
      ('en', 'https://cymbra.app/en/terms/', 'https://cymbra.app/en/privacy/'),
      ('fr', 'https://cymbra.app/cgu/', 'https://cymbra.app/confidentialite/'),
    ]) {
      testWidgets('the legal pages, in $language, for a guest too', (
        tester,
      ) async {
        final launcher = RecordingLauncher();
        await pumpAccountPage(
          tester,
          const SettingsScreen(),
          guest: true,
          locale: Locale(language),
          overrides: [legalLinkLauncherProvider.overrideWithValue(launcher)],
        );
        await tapKey(tester, 'settings-terms');
        await tapKey(tester, 'settings-privacy-policy');
        expect(launcher.opened.map((u) => '$u'), [terms, privacy]);
      });
    }

    testWidgets('the licences', (tester) async {
      await pumpAccountPage(tester, const SettingsScreen(), guest: true);
      await tapKey(tester, 'settings-credits');
      expect(find.byType(CreditsScreen), findsOneWidget);
    });
  });

  testWidgets('the theme applies and is kept', (tester) async {
    final c = await pumpAccountPage(tester, const SettingsScreen());
    Color background() => tester
        .widgetList<Scaffold>(find.byType(Scaffold))
        .last
        .backgroundColor!;
    await tester.tap(find.text(_l10n.settingsThemeDark));
    await tester.pumpAndSettle();
    final dark = background();
    await tester.tap(find.text(_l10n.settingsThemeLight));
    await tester.pumpAndSettle();
    expect(c.read(appThemeChoiceNotifierProvider), AppThemeChoice.light);
    expect(background(), isNot(dark));
  });

  group('password', () {
    testWidgets('an account without one adds it', (tester) async {
      await pumpAccountPage(tester, const SettingsScreen());
      expect(find.text(_l10n.settingsAddPassword), findsOneWidget);
      await tapKey(tester, 'settings-password');
      expect(find.byType(SetPasswordScreen), findsOneWidget);
    });

    testWidgets('changing it ends the session here too', (tester) async {
      final auth = FakeAuthService();
      final c = await pumpAccountPage(
        tester,
        const SettingsScreen(),
        auth: auth,
        account: _account([linkedLocal]),
      );
      expect(find.text(_l10n.settingsChangePassword), findsOneWidget);
      await tapKey(tester, 'settings-password');
      expect(find.text(_l10n.changePasswordBody), findsOneWidget);
      await tapKey(tester, 'confirm-action');
      expect(find.byType(ForgotPasswordScreen), findsOneWidget);
      expect(find.text('a@x.dev'), findsOneWidget);

      await tapKey(tester, 'forgot-request');
      await tester.enterText(find.byKey(const Key('forgot-code')), 'code');
      await tester.enterText(
        find.byKey(const Key('forgot-new-password')),
        'a long password',
      );
      await tapKey(tester, 'forgot-reset');
      expect(auth.calls, contains('resetPassword:code'));
      expect(c.read(sessionNotifierProvider), isA<SessionUnauthenticated>());
      expect(find.text('first page'), findsOneWidget);
    });

    testWidgets('leaving before the end changes nothing', (tester) async {
      final c = await pumpAccountPage(
        tester,
        const SettingsScreen(),
        account: _account([linkedLocal]),
      );
      await tapKey(tester, 'settings-password');
      await tapKey(tester, 'confirm-action');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(c.read(sessionNotifierProvider), isA<SessionAuthenticated>());
    });

    testWidgets('cannot be opened while the ways to sign in are unknown', (
      tester,
    ) async {
      await pumpAccountPage(
        tester,
        const SettingsScreen(),
        account: FakeAccountService(
          account: fakeAccount(handle: 'bob'),
          listIdentitiesError: const AuthException(AuthError.unavailable),
        ),
      );
      await tapKey(tester, 'settings-password');
      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(find.byType(SetPasswordScreen), findsNothing);
    });
  });

  group('privacy', () {
    testWidgets('sharing the usage statistics', (tester) async {
      final c = await pumpAccountPage(tester, const SettingsScreen());
      expect(_switchOn(tester, 'settings-usage'), isTrue);
      await tapKey(tester, 'settings-usage');
      expect(c.read(usageConsentProvider), isFalse);
      expect(_switchOn(tester, 'settings-usage'), isFalse);
    });

    testWidgets('making the profile private asks nothing', (tester) async {
      final profile = _profile('public');
      when(
        profile.setProfileVisibility('private'),
      ).thenAnswer((_) async => 'private');
      await pumpAccountPage(tester, const SettingsScreen(), profile: profile);
      expect(_switchOn(tester, 'settings-public-profile'), isTrue);
      await tapKey(tester, 'settings-public-profile');
      verify(profile.setProfileVisibility('private')).called(1);
      verify(profile.getPlayerProfile('user-1')).called(2);
      expect(find.byType(BirthDateDialog), findsNothing);
    });

    testWidgets('a player already checked is not asked again', (tester) async {
      final profile = _profile('private');
      when(
        profile.setProfileVisibility('public'),
      ).thenAnswer((_) async => 'public');
      await pumpAccountPage(tester, const SettingsScreen(), profile: profile);
      await tapKey(tester, 'settings-public-profile');
      expect(find.byType(BirthDateDialog), findsNothing);
      verify(profile.getPlayerProfile('user-1')).called(2);
    });

    final now = [nowFnProvider.overrideWithValue(() => DateTime(2026, 12, 27))];

    MockProfileService asksForDate() {
      final profile = _profile('private');
      when(
        profile.setProfileVisibility('public'),
      ).thenAnswer((_) async => throw const GrpcError.failedPrecondition());
      return profile;
    }

    testWidgets('the date of birth is asked for when the server needs it', (
      tester,
    ) async {
      final profile = asksForDate();
      final date = DateTime(2000, 2, 29);
      when(
        profile.setProfileVisibility('public', dateOfBirth: date),
      ).thenAnswer((_) async => 'public');
      await pumpAccountPage(
        tester,
        const SettingsScreen(),
        profile: profile,
        overrides: now,
      );
      await tapKey(tester, 'settings-public-profile');
      expect(find.byType(BirthDateDialog), findsOneWidget);
      // Not possible before a whole date is picked.
      await tapKey(tester, 'birth-continue');
      expect(find.byType(BirthDateDialog), findsOneWidget);

      await _pick(tester, 'birth-day', '29');
      await _pick(tester, 'birth-month', 'February');
      await _pick(tester, 'birth-year', '2000');
      await tapKey(tester, 'birth-continue');
      verify(
        profile.setProfileVisibility('public', dateOfBirth: date),
      ).called(1);
      expect(find.byType(BirthDateDialog), findsNothing);
    });

    testWidgets('a day the month does not have is dropped', (tester) async {
      await pumpAccountPage(
        tester,
        const SettingsScreen(),
        profile: asksForDate(),
        overrides: now,
      );
      await tapKey(tester, 'settings-public-profile');
      await _pick(tester, 'birth-day', '31');
      expect(find.text('31'), findsOneWidget);
      await _pick(tester, 'birth-month', 'April');
      expect(find.text('31'), findsNothing);
    });

    testWidgets('too young: told, and the profile stays private', (
      tester,
    ) async {
      final profile = asksForDate();
      when(
        profile.setProfileVisibility(
          'public',
          dateOfBirth: argThat(isNotNull, named: 'dateOfBirth'),
        ),
      ).thenAnswer((_) async => throw const GrpcError.failedPrecondition());
      await pumpAccountPage(
        tester,
        const SettingsScreen(),
        profile: profile,
        overrides: now,
      );
      await tapKey(tester, 'settings-public-profile');
      await _pick(tester, 'birth-day', '1');
      await _pick(tester, 'birth-month', 'January');
      await _pick(tester, 'birth-year', '2000');
      await tapKey(tester, 'birth-continue');
      expect(find.text(_l10n.profileTooYoung), findsOneWidget);
      expect(_switchOn(tester, 'settings-public-profile'), isFalse);
    });

    testWidgets('giving up the date sends nothing more', (tester) async {
      final profile = asksForDate();
      await pumpAccountPage(
        tester,
        const SettingsScreen(),
        profile: profile,
        overrides: now,
      );
      await tapKey(tester, 'settings-public-profile');
      await tester.tap(find.text(_l10n.cancel));
      await tester.pumpAndSettle();
      verify(profile.setProfileVisibility('public')).called(1);
      expect(_switchOn(tester, 'settings-public-profile'), isFalse);
    });

    testWidgets('another failure is told without its technical cause', (
      tester,
    ) async {
      final profile = _profile('private');
      when(
        profile.setProfileVisibility('public'),
      ).thenAnswer((_) async => throw const GrpcError.unavailable('boom'));
      await pumpAccountPage(tester, const SettingsScreen(), profile: profile);
      await tapKey(tester, 'settings-public-profile');
      expect(find.text(_l10n.profileVisibilityError), findsOneWidget);
    });
  });

  group('version', () {
    testWidgets('is stated', (tester) async {
      await pumpAccountPage(tester, const SettingsScreen());
      expect(find.text('2.0.0'), findsOneWidget);
    });

    testWidgets('looks for a new one where the app updates itself', (
      tester,
    ) async {
      final update = _IdleUpdate();
      await pumpAccountPage(
        tester,
        const SettingsScreen(),
        overrides: [
          appPlatformProvider.overrideWithValue(AppPlatform.linux),
          desktopUpdateEnabledProvider.overrideWithValue(true),
          updateProvider.overrideWith(() => update),
        ],
      );
      expect(find.text(_l10n.updateCurrentVersion('2.0.0')), findsOneWidget);
      await tapKey(tester, 'settings-version');
      expect(update.checks, 1);
      expect(find.text(_l10n.updateUpToDateStatus), findsOneWidget);
    });
  });

  group('erasing the Music data', () {
    Future<FakeMusicDataService> open(
      WidgetTester tester, {
      Object? error,
    }) async {
      final server = FakeMusicDataService(error: error);
      final device = MockMusicLocalData();
      await pumpAccountPage(
        tester,
        const SettingsScreen(),
        overrides: [
          musicDataServiceProvider.overrideWithValue(server),
          musicLocalDataProvider.overrideWithValue(device),
        ],
      );
      await tapKey(tester, 'settings-erase-music');
      expect(find.text(_l10n.eraseMusicDataBody), findsOneWidget);
      return server;
    }

    testWidgets('keeping the data changes nothing', (tester) async {
      final server = await open(tester);
      await tapKey(tester, 'erase-keep');
      expect(server.erasures, 0);
      expect(find.text(_l10n.eraseMusicDataTitle), findsNothing);
      expect(find.byType(DonePill), findsNothing);
    });

    testWidgets('confirmed: erased, said, and still signed in', (tester) async {
      final server = await open(tester);
      await tapKey(tester, 'erase-confirm');
      expect(server.erasures, 1);
      expect(find.text(_l10n.eraseMusicDataDone), findsOneWidget);
      expect(find.byType(SettingsScreen), findsOneWidget);
      await tester.pump(kDonePillDuration);
      await tester.pump();
      expect(find.byType(DonePill), findsNothing);
    });

    testWidgets('no answer: a plain message, nothing technical', (
      tester,
    ) async {
      final server = await open(tester, error: Exception('UNAVAILABLE'));
      await tapKey(tester, 'erase-confirm');
      expect(server.erasures, 0);
      expect(find.text(_l10n.eraseMusicDataFailed), findsOneWidget);
      expect(find.textContaining('UNAVAILABLE'), findsNothing);
      expect(find.byType(DonePill), findsNothing);
    });
  });
}
