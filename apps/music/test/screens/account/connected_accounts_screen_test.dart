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
import 'package:music/components/quiet_buttons.dart';
import 'package:music/l10n/gen/app_localizations_en.dart';
import 'package:music/screens/account/connected_accounts_screen.dart';
import 'package:music/screens/account/set_password_screen.dart';
import 'package:music/screens/auth/otp_verify_screen.dart';
import 'package:music/services/account_service.dart';
import 'package:music/services/auth_service.dart';

import '../../support/auth_fakes.dart';
import '../../support/auth_harness.dart';
import '../../support/settings_harness.dart';

final _l10n = AppLocalizationsEn();

FakeAccountService _account(List<LinkedIdentity> identities) =>
    FakeAccountService(
      account: fakeAccount(handle: 'bob'),
      identities: [...identities],
    );

void main() {
  group('ConnectedAccountsScreen', () {
    testWidgets('one line per method, linked or not', (tester) async {
      await pumpAccountPage(
        tester,
        const ConnectedAccountsScreen(),
        account: _account([linkedGoogle, linkedLocal]),
      );
      for (final provider in ['google', 'apple', 'local']) {
        expect(find.byKey(Key('method-$provider')), findsOneWidget);
      }
      expect(
        find.text(_l10n.signInMethodLinkedOn('March 12, 2026')),
        findsNWidgets(2),
      );
      expect(find.byKey(const Key('link-apple')), findsOneWidget);
      expect(find.text(_l10n.signInMethodsSame), findsOneWidget);
    });

    testWidgets('the only method cannot be removed, and says so', (
      tester,
    ) async {
      await pumpAccountPage(tester, const ConnectedAccountsScreen());
      expect(find.text(_l10n.signInMethodOnly), findsOneWidget);
      expect(find.byKey(const Key('unlink-google')), findsNothing);
      expect(find.text(_l10n.signInMethodsAdvice('Google')), findsOneWidget);
    });

    testWidgets('a method this device cannot open is not offered', (
      tester,
    ) async {
      await pumpAccountPage(
        tester,
        const ConnectedAccountsScreen(),
        oidc: FakeOidcTokenSource(
          googleAvailable: false,
          appleAvailable: false,
        ),
      );
      // Linked: listed all the same.
      expect(find.byKey(const Key('method-google')), findsOneWidget);
      expect(find.byKey(const Key('method-apple')), findsNothing);
    });

    testWidgets('linking shows on the line', (tester) async {
      final auth = FakeAuthService();
      final account = _account([linkedGoogle]);
      await pumpAccountPage(
        tester,
        const ConnectedAccountsScreen(),
        auth: auth,
        account: account,
      );
      account.identities = [linkedGoogle, linkedApple];
      await tapKey(tester, 'link-apple');
      expect(auth.calls, ['linkIdentity:apple-id-token']);
      expect(find.byKey(const Key('unlink-apple')), findsOneWidget);
    });

    testWidgets('a method of another account is refused, and told', (
      tester,
    ) async {
      await pumpAccountPage(
        tester,
        const ConnectedAccountsScreen(),
        auth: FakeAuthService()
          ..linkErrors.add(const AuthException(AuthError.alreadyExists)),
      );
      await tapKey(tester, 'link-apple');
      expect(find.text(_l10n.authErrAlreadyLinkedElsewhere), findsOneWidget);
    });

    testWidgets('removing asks first, and names what stays', (tester) async {
      final auth = FakeAuthService();
      final account = _account([linkedGoogle, linkedApple]);
      await pumpAccountPage(
        tester,
        const ConnectedAccountsScreen(),
        auth: auth,
        account: account,
      );
      await tapKey(tester, 'unlink-apple');
      expect(
        find.text(_l10n.signInMethodRemoveBody('Apple', 'Google')),
        findsOneWidget,
      );
      await tester.tap(find.text(_l10n.cancel));
      await tester.pumpAndSettle();
      expect(auth.calls, isEmpty);

      await tapKey(tester, 'unlink-apple');
      account.identities = [linkedGoogle];
      await tapKey(tester, 'confirm-action');
      expect(auth.calls, ['unlinkIdentity:apple:apple-sub']);
      expect(find.text(_l10n.signInMethodOnly), findsOneWidget);
    });

    testWidgets('a list that cannot be read is told, and read again', (
      tester,
    ) async {
      final account = _account([linkedGoogle])
        ..listIdentitiesError = const AuthException(AuthError.unavailable);
      await pumpAccountPage(
        tester,
        const ConnectedAccountsScreen(),
        account: account,
      );
      expect(find.text(_l10n.connectedAccountsError), findsOneWidget);
      account.listIdentitiesError = null;
      await tester.tap(find.text(_l10n.retry));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('method-google')), findsOneWidget);
    });

    testWidgets('each button names its method to a screen reader', (
      tester,
    ) async {
      await pumpAccountPage(tester, const ConnectedAccountsScreen());
      final button = tester.widget<RowButton>(
        find.byKey(const Key('link-apple')),
      );
      expect(button.semanticLabel, 'Link Apple');
    });
  });

  group('SetPasswordScreen', () {
    Future<void> fill(WidgetTester tester, String password) async {
      await tester.enterText(
        find.byKey(const Key('set-password-email')),
        'a@x.dev',
      );
      await tester.enterText(
        find.byKey(const Key('set-password-password')),
        password,
      );
      await tapKey(tester, 'set-password-submit');
    }

    for (final size in [desktopSize, phoneSize]) {
      testWidgets('asks for the code, then the list is read again ($size)', (
        tester,
      ) async {
        final auth = FakeAuthService();
        final account = _account([linkedGoogle]);
        await pumpAccountPage(
          tester,
          const ConnectedAccountsScreen(),
          auth: auth,
          account: account,
          size: size,
        );
        await tapKey(tester, 'link-local');
        expect(find.byType(SetPasswordScreen), findsOneWidget);
        await fill(tester, 'a long password');
        expect(auth.calls, ['setLocalCredential:a@x.dev']);
        expect(find.byType(OtpVerifyScreen), findsOneWidget);

        account.identities = [linkedGoogle, linkedLocal];
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.byType(SetPasswordScreen), findsNothing);
        expect(find.byKey(const Key('unlink-local')), findsOneWidget);
      });
    }

    testWidgets('a short password is refused here', (tester) async {
      final auth = FakeAuthService();
      await pumpAccountPage(tester, const SetPasswordScreen(), auth: auth);
      await fill(tester, 'short');
      expect(auth.calls, isEmpty);
      // The condition, and the same one as an error.
      expect(find.text(_l10n.passwordMinChars(12)), findsNWidgets(2));
    });

    testWidgets('an address already used is told once', (tester) async {
      await pumpAccountPage(
        tester,
        const ConnectedAccountsScreen(),
        auth: FakeAuthService()
          ..setLocalCredentialError = const AuthException(
            AuthError.alreadyExists,
          ),
      );
      await tapKey(tester, 'link-local');
      await fill(tester, 'a long password');
      expect(find.byType(SetPasswordScreen), findsOneWidget);
      expect(find.text(_l10n.authErrAlreadyExists), findsOneWidget);
    });

    testWidgets('the password can be shown', (tester) async {
      await pumpAccountPage(tester, const SetPasswordScreen());
      TextField field() => tester.widget<TextField>(
        find.byKey(const Key('set-password-password')),
      );
      expect(field().obscureText, isTrue);
      await tester.tap(find.byTooltip(_l10n.passwordShow));
      await tester.pump();
      expect(field().obscureText, isFalse);
    });
  });
}
