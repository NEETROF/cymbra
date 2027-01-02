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

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/services/account_service.dart';
import 'package:music/services/legal_links.dart';
import 'package:music/services/profile_service.dart';
import 'package:music/services/token_store.dart';
import 'package:music/services/update/app_version.dart';
import 'package:music/services/update/desktop_update_service.dart';
import 'package:music/state/app_locale.dart';
import 'package:music/state/session_notifier.dart';

import 'auth_fakes.dart';
import 'auth_harness.dart';
import 'localized.dart';

const phoneSize = Size(956, 440);
const desktopSize = Size(1440, 900);

/// Records every address asked to open, without a browser.
class RecordingLauncher implements LegalLinkLauncher {
  final List<Uri> opened = [];

  @override
  Future<void> open(Uri url) async => opened.add(url);
}

/// Keeps the pages that show the profile off the network.
class _PrivateProfileService extends Fake implements ProfileService {
  @override
  Future<PlayerProfile> getPlayerProfile(String userId) async => PlayerProfile(
    userId: userId,
    handle: 'bob',
    displayName: null,
    visibility: 'private',
  );
}

LinkedIdentity linkedIdentity(String provider, {String? subject}) =>
    LinkedIdentity(
      provider: provider,
      subject: subject ?? '$provider-sub',
      linkedAt: DateTime(2026, 3, 12),
    );

final linkedLocal = linkedIdentity(
  LinkedIdentity.providerLocal,
  subject: 'a@x.dev',
);
final linkedGoogle = linkedIdentity(LinkedIdentity.providerGoogle);
final linkedApple = linkedIdentity(LinkedIdentity.providerApple);

/// An unsigned `id_token` for the account [subject].
String fakeIdToken(String subject) =>
    'h.${base64Url.encode(utf8.encode(jsonEncode({'sub': subject}))).replaceAll('=', '')}.s';

/// Pumps [home] over a first page, for a player who is signed in unless
/// [guest]. Closing [home] shows "first page".
Future<ProviderContainer> pumpAccountPage(
  WidgetTester tester,
  Widget home, {
  bool guest = false,
  FakeAuthService? auth,
  FakeAccountService? account,
  FakeOidcTokenSource? oidc,
  ProfileService? profile,
  Size size = desktopSize,
  Locale locale = const Locale('en'),
  List<Override> overrides = const [],
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(
    overrides: [
      ...authOverrides(
        store: guest
            ? FakeTokenStore(guest: true)
            : FakeTokenStore(
                tokens: const StoredTokens(accessToken: 'a', refreshToken: 'r'),
              ),
        auth: auth,
        account:
            account ??
            FakeAccountService(
              account: fakeAccount(handle: 'bob'),
              identities: [linkedGoogle],
            ),
        oidc: oidc,
      ),
      deviceLocaleProvider.overrideWithValue(locale),
      currentAppVersionProvider.overrideWith(
        (_) async => AppVersion.tryParse('2.0.0+1'),
      ),
      profileServiceProvider.overrideWithValue(
        profile ?? _PrivateProfileService(),
      ),
      ...overrides,
    ],
  );
  addTearDown(container.dispose);
  container.read(sessionNotifierProvider);
  await tester.runAsync(pumpEventQueue);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: localizedApp(
        const Scaffold(body: Text('first page')),
        locale: locale,
      ),
    ),
  );
  tester
      .state<NavigatorState>(find.byType(Navigator))
      .push(MaterialPageRoute<void>(builder: (_) => home))
      .ignore();
  await tester.pumpAndSettle();
  return container;
}

Future<void> tapKey(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}
