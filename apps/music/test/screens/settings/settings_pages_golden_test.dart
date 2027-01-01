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
import 'package:music/screens/account/connected_accounts_screen.dart';
import 'package:music/screens/account/set_password_screen.dart';
import 'package:music/screens/credits_screen.dart';
import 'package:music/screens/licenses_screen.dart';
import 'package:music/screens/settings/account_dialogs.dart';
import 'package:music/screens/settings_screen.dart';
import 'package:music/services/account_service.dart';
import 'package:music/state/app_theme_choice.dart';
import 'package:music/state/drums_access.dart';
import 'package:music/state/now_provider.dart';
import 'package:music/state/sign_out.dart';
import 'package:music/state/software_licences.dart';
import 'package:music/widgets/done_pill.dart';

import '../../support/auth_fakes.dart';
import '../../support/auth_harness.dart';
import '../../support/settings_harness.dart';

/// Golden images of the settings and account pages, to compare with their
/// drawings (`design/music/project/Refonte-<name>-*`). Each is dark on a phone
/// and light on a computer; the settings page and the erasure of the Music data
/// are in every format and theme.
/// Refresh on macOS with
/// `flutter test --tags golden --update-goldens test/screens/settings`.
void main() {
  const phone = _Format('phone', phoneSize, TargetPlatform.iOS, 136);
  const tablet = _Format('tablet', Size(1376, 1032), TargetPlatform.iOS, 200);
  const desktop = _Format('desktop', desktopSize, TargetPlatform.macOS, 216);

  Future<void> account(WidgetTester tester, String key) async {
    // On a phone the row is in its own group.
    if (find.byKey(Key(key)).evaluate().isEmpty) {
      await tester.tap(find.text('Mon compte'));
      await tester.pumpAndSettle();
    }
    await tapKey(tester, key);
  }

  final pages = <_Page>[
    const _Page('settings', SettingsScreen(), everywhere: true),
    const _Page('settings_guest', SettingsScreen(), guest: true),
    const _Page('connections', ConnectedAccountsScreen()),
    _Page(
      'connections_remove',
      const ConnectedAccountsScreen(),
      identities: [linkedGoogle, linkedApple],
      act: (tester) => tapKey(tester, 'unlink-apple'),
    ),
    for (final (name, step) in [
      ('signout_sending', SignOutStep.sending),
      ('signout_failed', SignOutStep.failed),
      ('signout_offline', SignOutStep.offline),
    ])
      _Page(
        name,
        const SettingsScreen(),
        everywhere: true,
        signOut: step,
        act: (tester) => account(tester, 'settings-signout'),
      ),
    _Page(
      'signout_everywhere',
      const SettingsScreen(),
      act: (tester) => account(tester, 'settings-signout-all'),
    ),
    _Page(
      'delete_account',
      const SettingsScreen(),
      act: (tester) => account(tester, 'settings-delete'),
    ),
    _Page(
      'delete_account_password',
      const SettingsScreen(),
      identities: [linkedLocal],
      act: (tester) => account(tester, 'settings-delete'),
    ),
    _Page(
      'erase_music_data',
      const SettingsScreen(),
      everywhere: true,
      act: (tester) => account(tester, 'settings-erase-music'),
    ),
    _Page(
      'music_data_erased',
      const SettingsScreen(),
      everywhere: true,
      act: (tester) async {
        await account(tester, 'settings-erase-music');
        await tapKey(tester, 'erase-confirm');
      },
    ),
    // Not drawn: the drawings have one way to sign in only.
    _Page(
      'delete_account_choice',
      const SettingsScreen(),
      identities: [linkedLocal, linkedGoogle, linkedApple],
      act: (tester) => account(tester, 'settings-delete'),
    ),
    _Page(
      'delete_account_elsewhere',
      const SettingsScreen(),
      identities: [linkedApple],
      apple: false,
      act: (tester) => account(tester, 'settings-delete'),
    ),
    _Page(
      'birth_date',
      const SettingsScreen(),
      act: (tester) async {
        askBirthDate(tester.element(find.text('Réglages'))).ignore();
      },
    ),
    const _Page('set_password', SetPasswordScreen(), fullWindow: true),
    const _Page('credits', CreditsScreen()),
    const _Page('licences', LicensesScreen()),
  ];

  for (final page in pages) {
    final cases = [
      (phone, AppThemeChoice.dark),
      (desktop, AppThemeChoice.light),
      if (page.everywhere) ...[
        (phone, AppThemeChoice.light),
        (desktop, AppThemeChoice.dark),
        (tablet, AppThemeChoice.dark),
        (tablet, AppThemeChoice.light),
      ],
    ];
    for (final (format, theme) in cases) {
      final name = '${page.name}_${theme.name}_${format.name}';
      testWidgets(
        name,
        tags: 'golden',
        variant: TargetPlatformVariant.only(format.platform),
        (tester) async {
          WidgetsApp.debugAllowBannerOverride = false;
          addTearDown(() => WidgetsApp.debugAllowBannerOverride = true);
          await pumpAccountPage(
            tester,
            page.fullWindow
                ? page.screen
                // The rail has its own images: only its room is kept.
                : Padding(
                    padding: EdgeInsets.only(left: format.rail),
                    child: page.screen,
                  ),
            guest: page.guest,
            size: format.size,
            locale: const Locale('fr'),
            account: FakeAccountService(
              account: fakeAccount(handle: 'camille'),
              identities: page.identities ?? [linkedGoogle],
            ),
            oidc: FakeOidcTokenSource(appleAvailable: page.apple),
            overrides: [
              appThemeChoiceNotifierProvider.overrideWith(() => _Theme(theme)),
              drumsEnabledProvider.overrideWithValue(true),
              nowFnProvider.overrideWithValue(() => DateTime(2026, 12, 27)),
              softwareLicencesProvider.overrideWith((_) async => _licences),
              if (page.signOut case final step?)
                signOutProvider.overrideWith(() => _SigningOut(step)),
            ],
          );
          await page.act?.call(tester);
          await tester.pumpAndSettle();
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('goldens/$name.png'),
          );
          // Lets the message of a finished erasure go.
          await tester.pump(kDonePillDuration);
        },
      );
    }
  }
}

final _licences = [
  for (final name in ['audio_session', 'Bravura', 'flutter', 'midir'])
    (
      name: name,
      texts: ['SIL OPEN FONT LICENSE Version 1.1 - 26 February 2007'],
    ),
];

class _Format {
  const _Format(this.name, this.size, this.platform, this.rail);
  final String name;
  final Size size;
  final TargetPlatform platform;
  final double rail;
}

class _Page {
  const _Page(
    this.name,
    this.screen, {
    this.guest = false,
    this.fullWindow = false,
    this.everywhere = false,
    this.identities,
    this.apple = true,
    this.signOut,
    this.act,
  });
  final String name;
  final Widget screen;
  final bool guest;
  final bool fullWindow;

  /// In every format and theme, instead of one of each.
  final bool everywhere;
  final List<LinkedIdentity>? identities;

  /// Whether the device can open the window of Apple.
  final bool apple;

  /// Where signing out stays once asked for, with three things to send.
  final SignOutStep? signOut;
  final Future<void> Function(WidgetTester tester)? act;
}

class _SigningOut extends SignOut {
  _SigningOut(this._step);
  final SignOutStep _step;

  @override
  Future<void> ask() async => state = (step: _step, count: 3);
}

class _Theme extends AppThemeChoiceNotifier {
  _Theme(this._choice);
  final AppThemeChoice _choice;

  @override
  AppThemeChoice build() => _choice;
}
