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
import 'package:music/l10n/gen/app_localizations_en.dart';
import 'package:music/screens/auth/delete_account_screen.dart';
import 'package:music/screens/settings_screen.dart';
import 'package:music/services/account_service.dart';
import 'package:music/services/auth_service.dart';
import 'package:music/state/account_deletion.dart';
import 'package:music/state/session_notifier.dart';
import 'package:music/state/session_state.dart';

import '../../support/auth_fakes.dart';
import '../../support/auth_harness.dart';
import '../../support/settings_harness.dart';

final _l10n = AppLocalizationsEn();

/// Opens the confirmation from the settings.
Future<ProviderContainer> _open(
  WidgetTester tester, {
  required FakeAccountService account,
  FakeAuthService? auth,
  FakeOidcTokenSource? oidc,
}) async {
  final c = await pumpAccountPage(
    tester,
    const SettingsScreen(),
    account: account,
    auth: auth,
    oidc: oidc,
  );
  await tapKey(tester, 'settings-delete');
  return c;
}

FakeAccountService _account(
  List<LinkedIdentity> identities, {
  AuthException? deleteError,
}) => FakeAccountService(
  account: fakeAccount(handle: 'bob'),
  identities: identities,
  deleteError: deleteError,
);

void _expectKept(FakeAccountService account, ProviderContainer c) {
  expect(account.calls, isNot(contains('deleteAccount')));
  expect(c.read(sessionNotifierProvider), isA<SessionAuthenticated>());
}

void main() {
  testWidgets('nothing happens before the confirmation', (tester) async {
    final account = _account([linkedGoogle]);
    final oidc = FakeOidcTokenSource();
    final c = await _open(tester, account: account, oidc: oidc);
    expect(find.text(_l10n.deleteAccountBody), findsOneWidget);
    expect(find.text(_l10n.deleteAccountReauth('Google')), findsOneWidget);
    expect(oidc.calls, isEmpty);
    await tapKey(tester, 'delete-keep');
    expect(find.byType(DeleteAccountDialog), findsNothing);
    _expectKept(account, c);
  });

  testWidgets('Google: confirmed, checked, then deleted', (tester) async {
    final account = _account([linkedGoogle]);
    final auth = FakeAuthService();
    final token = fakeIdToken(linkedGoogle.subject);
    final oidc = FakeOidcTokenSource(googleToken: token);
    final c = await _open(tester, account: account, auth: auth, oidc: oidc);
    await tapKey(tester, 'delete-confirm');
    // The account picker, not the account the phone remembers.
    expect(oidc.calls, ['google:forceChooser']);
    expect(auth.calls, ['signInOidc:$token']);
    expect(account.calls, contains('deleteAccount'));
    expect(c.read(sessionNotifierProvider), isA<SessionUnauthenticated>());
    expect(find.text('first page'), findsOneWidget);
  });

  testWidgets('Google: another account is refused before the server hears', (
    tester,
  ) async {
    final account = _account([linkedGoogle]);
    final auth = FakeAuthService();
    final c = await _open(
      tester,
      account: account,
      auth: auth,
      oidc: FakeOidcTokenSource(googleToken: fakeIdToken('someone-else')),
    );
    await tapKey(tester, 'delete-confirm');
    expect(find.text(_l10n.deleteAccountFailed), findsOneWidget);
    expect(auth.calls, isEmpty);
    _expectKept(account, c);
  });

  testWidgets('closing the Google window keeps the account', (tester) async {
    final account = _account([linkedGoogle]);
    final c = await _open(
      tester,
      account: account,
      oidc: FakeOidcTokenSource(googleToken: null),
    );
    await tapKey(tester, 'delete-confirm');
    expect(find.byType(DeleteAccountDialog), findsOneWidget);
    expect(find.text(_l10n.deleteAccountFailed), findsNothing);
    _expectKept(account, c);
  });

  testWidgets('a browser that fails is told, not thrown', (tester) async {
    final account = _account([linkedGoogle]);
    final c = await _open(
      tester,
      account: account,
      oidc: FakeOidcTokenSource(googleError: StateError('browser')),
    );
    await tapKey(tester, 'delete-confirm');
    expect(find.text(_l10n.deleteAccountFailed), findsOneWidget);
    _expectKept(account, c);
  });

  testWidgets('Apple, when it is the only way in', (tester) async {
    final account = _account([linkedApple]);
    final oidc = FakeOidcTokenSource(
      appleToken: fakeIdToken(linkedApple.subject),
    );
    await _open(tester, account: account, oidc: oidc);
    expect(find.text(_l10n.deleteAccountReauth('Apple')), findsOneWidget);
    await tapKey(tester, 'delete-confirm');
    expect(oidc.calls, ['apple']);
    expect(account.calls, contains('deleteAccount'));
  });

  testWidgets('a password is asked for when the account has one', (
    tester,
  ) async {
    final account = _account([linkedGoogle, linkedLocal]);
    final auth = FakeAuthService();
    await _open(tester, account: account, auth: auth);
    // Not possible while the field is empty.
    await tapKey(tester, 'delete-confirm');
    expect(auth.calls, isEmpty);
    await tester.enterText(find.byKey(const Key('delete-password')), 'secret');
    await tester.pump();
    await tapKey(tester, 'delete-confirm');
    expect(auth.calls, ['signInLocal:a@x.dev']);
    expect(account.calls, contains('deleteAccount'));
  });

  testWidgets('a forgotten password: Google does the check instead', (
    tester,
  ) async {
    final account = _account([linkedLocal, linkedGoogle]);
    final auth = FakeAuthService()
      ..signInError = const AuthException(AuthError.unauthenticated);
    final token = fakeIdToken(linkedGoogle.subject);
    final oidc = FakeOidcTokenSource(googleToken: token);
    final c = await _open(tester, account: account, auth: auth, oidc: oidc);
    await tester.enterText(find.byKey(const Key('delete-password')), 'wrong');
    await tester.pump();
    await tapKey(tester, 'delete-confirm');
    expect(find.text(_l10n.deleteAccountFailed), findsOneWidget);
    // Choosing another way only changes the question.
    await tapKey(tester, 'delete-use-google');
    expect(find.text(_l10n.deleteAccountFailed), findsNothing);
    expect(find.byKey(const Key('delete-password')), findsNothing);
    expect(find.text(_l10n.deleteAccountReauth('Google')), findsOneWidget);
    expect(find.byKey(const Key('delete-use-local')), findsOneWidget);
    expect(oidc.calls, isEmpty);
    _expectKept(account, c);
    auth.signInError = null;
    await tapKey(tester, 'delete-confirm');
    expect(oidc.calls, ['google:forceChooser']);
    expect(account.calls, contains('deleteAccount'));
  });

  testWidgets('no linked way works on this device: said, not tried', (
    tester,
  ) async {
    final account = _account([linkedApple]);
    final oidc = FakeOidcTokenSource(appleAvailable: false);
    final c = await _open(tester, account: account, oidc: oidc);
    expect(find.text(_l10n.deleteAccountElsewhere('Apple')), findsOneWidget);
    await tapKey(tester, 'delete-confirm');
    expect(oidc.calls, isEmpty);
    _expectKept(account, c);
  });

  testWidgets('a wrong password deletes nothing', (tester) async {
    final account = _account([linkedLocal]);
    final auth = FakeAuthService()
      ..signInError = const AuthException(AuthError.unauthenticated);
    final c = await _open(tester, account: account, auth: auth);
    await tester.enterText(find.byKey(const Key('delete-password')), 'wrong');
    await tester.pump();
    await tapKey(tester, 'delete-confirm');
    expect(find.text(_l10n.deleteAccountFailed), findsOneWidget);
    _expectKept(account, c);
  });

  testWidgets('the server refuses: told, and the check is closed', (
    tester,
  ) async {
    final account = _account([
      linkedLocal,
    ], deleteError: const AuthException(AuthError.unavailable));
    final auth = FakeAuthService();
    final c = await _open(tester, account: account, auth: auth);
    await tester.enterText(find.byKey(const Key('delete-password')), 'secret');
    await tester.pump();
    await tapKey(tester, 'delete-confirm');
    expect(find.text(_l10n.authErrUnavailable), findsOneWidget);
    expect(auth.calls, ['signInLocal:a@x.dev', 'logout:refresh-1']);
    expect(c.read(sessionNotifierProvider), isA<SessionAuthenticated>());
  });

  testWidgets('the ways to sign in cannot be read: told, and tried again', (
    tester,
  ) async {
    final account = _account([])
      ..listIdentitiesError = const AuthException(AuthError.unavailable);
    final c = await _open(tester, account: account);
    expect(find.text(_l10n.connectedAccountsError), findsOneWidget);
    expect(account.calls.where((c) => c == 'listIdentities'), hasLength(2));
    await tapKey(tester, 'delete-confirm');
    _expectKept(account, c);
  });

  test('a token that cannot be read stands for nobody', () {
    expect(idTokenSubject('not a token'), isNull);
    expect(idTokenSubject('a.b.c'), isNull);
    expect(idTokenSubject(fakeIdToken('me')), 'me');
  });
}
