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

@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/screens/auth/email_sign_in_screen.dart';
import 'package:music/screens/auth/email_sign_up_screen.dart';
import 'package:music/screens/auth/entry_screen.dart';
import 'package:music/screens/auth/forgot_password_screen.dart';
import 'package:music/screens/auth/otp_verify_screen.dart';
import 'package:music/screens/onboarding/sign_in_invitation.dart';
import 'package:music/state/app_locale.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/state/drums_access.dart';
import 'package:music/services/preferences_service.dart';
import '../../support/auth_fakes.dart';
import '../../support/auth_harness.dart';
import '../../support/localized.dart';

/// The shape of the code sent by e-mail.
const uuid = '3f9c1a7e-58d2-4b06-9e41-c27ab0d6f135';

/// A screen, and what is done on it before the picture.
typedef Shot = (
  Widget Function(ProviderContainer c),
  Future<void> Function(WidgetTester t)?,
);

/// The sign-in screens, named after their drawing (`Refonte-<name>-*`).
void main() {
  setUpAll(() => WidgetsApp.debugAllowBannerOverride = false);
  CatalogEntry piece(ProviderContainer c, String id) =>
      c.read(scoreCatalogProvider).firstWhere((e) => e.id == id);
  final shots = <String, Shot>{
    'connexion-texte': ((_) => const EntryScreen(), null),
    'connexion-email': (
      (_) => const EmailSignInScreen(),
      (t) async {
        await t.enterText(
          find.byKey(const Key('signin-email')),
          'camille@exemple.fr',
        );
        await t.enterText(
          find.byKey(const Key('signin-password')),
          'abcdefghij',
        );
      },
    ),
    'connexion-compte': (
      (_) => const EmailSignUpScreen(),
      (t) async {
        await t.enterText(
          find.byKey(const Key('signup-email')),
          'camille@exemple.fr',
        );
        await t.enterText(
          find.byKey(const Key('signup-password')),
          'abcdefghijklmn',
        );
      },
    ),
    'connexion-code': (
      (_) => const OtpVerifyScreen(email: 'camille@exemple.fr'),
      (t) async {
        await t.enterText(find.byKey(const Key('otp-code')), uuid);
      },
    ),
    'connexion-oubli': (
      (_) => const ForgotPasswordScreen(),
      (t) async {
        await t.enterText(
          find.byKey(const Key('forgot-email')),
          'camille@exemple.fr',
        );
      },
    ),
    'connexion-oubli-code': (
      (_) => const ForgotPasswordScreen(),
      (t) async {
        await t.enterText(
          find.byKey(const Key('forgot-email')),
          'camille@exemple.fr',
        );
        await t.tap(find.byKey(const Key('forgot-request')));
        await t.pumpAndSettle();
        await t.enterText(find.byKey(const Key('forgot-code')), uuid);
        await t.enterText(
          find.byKey(const Key('forgot-new-password')),
          'abcdefghijklmn',
        );
      },
    ),
    'connexion-oubli-fait': (
      (_) => const EmailSignInScreen(),
      (t) async {
        await t.tap(find.byKey(const Key('signin-forgot')));
        await t.pumpAndSettle();
        await t.enterText(
          find.byKey(const Key('forgot-email')),
          'camille@exemple.fr',
        );
        await t.tap(find.byKey(const Key('forgot-request')));
        await t.pumpAndSettle();
        await t.enterText(find.byKey(const Key('forgot-code')), uuid);
        await t.enterText(
          find.byKey(const Key('forgot-new-password')),
          'abcdefghijklmn',
        );
        await t.tap(find.byKey(const Key('forgot-reset')));
        await t.pumpAndSettle();
        await t.enterText(
          find.byKey(const Key('signin-password')),
          'abcdefghij',
        );
      },
    ),
    'invitation': (
      (c) => FirstRunInvitationScreen(
        entry: piece(c, 'catalog-01a2a827-6782-71a3-8fa4-37b4e780d276'),
        score: 72,
      ),
      null,
    ),
    'batterie-invitation': (
      (c) => FirstRunInvitationScreen(
        entry: piece(c, 'catalog-01a2ccfe-153b-7461-975c-8a0ac40a747f'),
        score: 72,
      ),
      null,
    ),
  };
  const formats = {
    'mobile': (Size(956, 440), TargetPlatform.iOS),
    'ordinateur': (Size(1440, 900), TargetPlatform.macOS),
  };
  for (final MapEntry(key: name, value: (build, act)) in shots.entries) {
    for (final MapEntry(key: format, value: (size, platform))
        in formats.entries) {
      final light = format == 'ordinateur';
      final file = '$name${light ? '-clair' : ''}-$format';
      testWidgets(file, variant: TargetPlatformVariant.only(platform), (
        t,
      ) async {
        t.view
          ..physicalSize = size
          ..devicePixelRatio = 1;
        if (format == 'mobile') {
          t.view
            ..padding = const FakeViewPadding(left: 62, right: 62, bottom: 21)
            ..viewPadding = const FakeViewPadding(
              left: 62,
              right: 62,
              bottom: 21,
            );
        }
        t.platformDispatcher.platformBrightnessTestValue = light
            ? Brightness.light
            : Brightness.dark;
        addTearDown(t.view.reset);
        addTearDown(t.platformDispatcher.clearAllTestValues);
        final c = ProviderContainer(
          overrides: [
            ...authOverrides(oidc: FakeOidcTokenSource()),
            drumsEnabledProvider.overrideWith((_) => true),
            deviceLocaleProvider.overrideWithValue(const Locale('fr')),
          ],
        );
        addTearDown(c.dispose);
        final prefs = c.read(preferencesServiceProvider);
        await prefs.setString('app_language', 'fr');
        await t.pumpWidget(
          UncontrolledProviderScope(
            container: c,
            child: localizedApp(
              Builder(builder: (_) => build(c)),
              locale: const Locale('fr'),
            ),
          ),
        );
        await t.pumpAndSettle();
        if (act != null) await act(t);
        await t.pumpAndSettle();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/$file.png'),
        );
      });
    }
  }
}
