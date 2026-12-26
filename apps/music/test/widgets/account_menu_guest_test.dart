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

// The guest account menu (change: open-app-without-sign-in-wall, spec
// `account-access`, "Guest mode is fully offline"): a guest reaches the
// subscription, help, language and legal pages without signing in, and never
// the entries that need an account.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/screens/auth/account_menu.dart';
import 'package:music/services/legal_links.dart';
import 'package:music/state/app_locale.dart';

import '../support/auth_fakes.dart';
import '../support/auth_harness.dart';
import '../support/localized.dart';

class _FixedLocale extends AppLocale {
  @override
  Locale build() => const Locale('en');
}

class _RecordingLauncher implements LegalLinkLauncher {
  final List<Uri> opened = [];
  @override
  Future<void> open(Uri url) async => opened.add(url);
}

Future<_RecordingLauncher> _pumpGuestMenu(WidgetTester tester) async {
  final launcher = _RecordingLauncher();
  await tester.binding.setSurfaceSize(const Size(1200, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...authOverrides(store: FakeTokenStore(guest: true)),
        appLocaleProvider.overrideWith(_FixedLocale.new),
        legalLinkLauncherProvider.overrideWithValue(launcher),
      ],
      child: localizedApp(const Scaffold(body: Center(child: AccountMenu()))),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('account-guest-menu')));
  await tester.pumpAndSettle();
  return launcher;
}

void main() {
  testWidgets('a guest menu offers everything that needs no account', (
    tester,
  ) async {
    await _pumpGuestMenu(tester);

    for (final key in [
      'account-language',
      'account-legal-terms',
      'account-legal-privacy',
      'account-legal-licenses',
    ]) {
      expect(find.byKey(Key(key)), findsOneWidget, reason: key);
    }
    // Signing in is the direct button next to the menu, and help keeps its own
    // app-bar icon, so neither is repeated here.
    expect(
      find.descendant(
        of: find.byType(PopupMenuItem<String>),
        matching: find.text('Sign in'),
      ),
      findsNothing,
    );
    expect(find.byKey(const Key('account-help')), findsNothing);
    // The account-bound entries stay out of a guest's reach.
    expect(find.byKey(const Key('account-profile')), findsNothing);
    expect(find.byKey(const Key('account-connected')), findsNothing);
    expect(find.byKey(const Key('account-signout-all')), findsNothing);
    expect(find.text('Sign out'), findsNothing);
    expect(find.text('Delete account'), findsNothing);
  });

  testWidgets('a guest opens the terms through the launcher', (tester) async {
    final launcher = await _pumpGuestMenu(tester);

    await tester.tap(find.byKey(const Key('account-legal-terms')));
    await tester.pumpAndSettle();

    expect(launcher.opened, [legalLinksFor('en').terms]);
  });
}
