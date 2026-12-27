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
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/components/brand_panel.dart';
import 'package:music/screens/auth/email_sign_in_screen.dart';
import 'package:music/screens/auth/email_sign_up_screen.dart';
import 'package:music/screens/auth/otp_verify_screen.dart';
import 'package:music/services/auth_service.dart';

import '../support/auth_fakes.dart';
import '../support/auth_harness.dart';
import '../support/localized.dart';

Future<ProviderContainer> _pump(
  WidgetTester tester,
  Widget child, {
  FakeAuthService? auth,
  FakeAccountService? account,
}) async {
  final c = authContainer(auth: auth, account: account);
  await tester.binding.setSurfaceSize(const Size(1200, 900));
  await tester.pumpWidget(
    UncontrolledProviderScope(container: c, child: localizedApp(child)),
  );
  return c;
}

const _goodPassword = 'longenoughpassword';

void main() {
  group('Email sign-up (task 5.1)', () {
    testWidgets('a weak password blocks submission', (tester) async {
      final auth = FakeAuthService();
      await _pump(tester, const EmailSignUpScreen(), auth: auth);

      await tester.enterText(find.byKey(const Key('signup-email')), 'a@x.dev');
      await tester.enterText(find.byKey(const Key('signup-password')), 'short');
      await tester.tap(find.byKey(const Key('signup-submit')));
      await tester.pump();

      expect(auth.calls, isEmpty); // never reached the backend
      expect(find.textContaining('least 12'), findsWidgets);
    });

    testWidgets('an existing email shows an in-use message', (tester) async {
      final auth = FakeAuthService()
        ..signUpError = const AuthException(AuthError.alreadyExists);
      await _pump(tester, const EmailSignUpScreen(), auth: auth);

      await tester.enterText(find.byKey(const Key('signup-email')), 'a@x.dev');
      await tester.enterText(
        find.byKey(const Key('signup-password')),
        _goodPassword,
      );
      await tester.tap(find.byKey(const Key('signup-submit')));
      await tester.pump();
      await tester.pump();

      expect(find.textContaining('already in use'), findsOneWidget);
    });

    testWidgets('success advances to OTP verification', (tester) async {
      await _pump(tester, const EmailSignUpScreen(), auth: FakeAuthService());

      await tester.enterText(find.byKey(const Key('signup-email')), 'a@x.dev');
      await tester.enterText(
        find.byKey(const Key('signup-password')),
        _goodPassword,
      );
      await tester.tap(find.byKey(const Key('signup-submit')));
      await tester.pumpAndSettle();

      expect(find.byType(OtpVerifyScreen), findsOneWidget);
    });
  });

  testWidgets('the keyboard of a small tablet does not squeeze the panel', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.binding.setSurfaceSize(const Size(1024, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: authContainer(auth: FakeAuthService()),
        child: localizedApp(
          const EmailSignInScreen(),
          locale: const Locale('fr'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final before = tester.getRect(find.byType(BrandPanel));

    final password = find.byKey(const Key('signin-password'));
    await tester.tap(password);
    await tester.pump();
    // 260 are left above it.
    tester.view.viewInsets = const FakeViewPadding(bottom: 340);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.getRect(find.byType(BrandPanel)), before);
    // The field being typed in is above the keyboard.
    expect(tester.getRect(password).bottom, lessThanOrEqualTo(260));
  });

  group('Localization', () {
    testWidgets('the sign-in screen renders in French', (tester) async {
      final c = authContainer(auth: FakeAuthService());
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: localizedApp(
            const EmailSignInScreen(),
            locale: const Locale('fr'),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Mot de passe oublié ?'), findsOneWidget);
      expect(find.text('Créer un compte'), findsOneWidget);
      // Field labels + button use the French strings.
      expect(find.text('Mot de passe'), findsWidgets);
    });
  });

  group('Email sign-in (task 5.3)', () {
    testWidgets('wrong credentials show an invalid-credentials message', (
      tester,
    ) async {
      final auth = FakeAuthService()
        ..signInError = const AuthException(AuthError.unauthenticated);
      await _pump(tester, const EmailSignInScreen(), auth: auth);

      await tester.enterText(find.byKey(const Key('signin-email')), 'a@x.dev');
      await tester.enterText(
        find.byKey(const Key('signin-password')),
        _goodPassword,
      );
      await tester.tap(find.byKey(const Key('signin-submit')));
      await tester.pump();
      await tester.pump();

      expect(
        find.textContaining('Incorrect email or password'),
        findsOneWidget,
      );
    });

    testWidgets('an unverified account routes to verification', (tester) async {
      final auth = FakeAuthService()
        ..signInError = const AuthException(AuthError.failedPrecondition);
      await _pump(tester, const EmailSignInScreen(), auth: auth);

      await tester.enterText(find.byKey(const Key('signin-email')), 'a@x.dev');
      await tester.enterText(
        find.byKey(const Key('signin-password')),
        _goodPassword,
      );
      await tester.tap(find.byKey(const Key('signin-submit')));
      await tester.pumpAndSettle();

      expect(find.byType(OtpVerifyScreen), findsOneWidget);
    });
  });

  group('OTP verify (task 5.2)', () {
    testWidgets('resend reports a new code was sent', (tester) async {
      await _pump(
        tester,
        const OtpVerifyScreen(email: 'a@x.dev'),
        auth: FakeAuthService(),
      );

      await tester.tap(find.byKey(const Key('otp-resend')));
      await tester.pump();
      await tester.pump();

      expect(find.textContaining('new code was sent'), findsOneWidget);
    });

    testWidgets('a rate-limited resend tells the user to wait', (tester) async {
      final auth = FakeAuthService()
        ..resendError = const AuthException(AuthError.rateLimited);
      await _pump(tester, const OtpVerifyScreen(email: 'a@x.dev'), auth: auth);

      await tester.tap(find.byKey(const Key('otp-resend')));
      await tester.pump();
      await tester.pump();

      expect(find.textContaining('Too many attempts'), findsOneWidget);
    });

    // The emailed code is a UUID (backend mints `Uuid::new_v4()`), so a number pad
    // cannot type it — on iPad it left the field unfillable without a paste.
    testWidgets('the code field takes text, not digits', (tester) async {
      await _pump(
        tester,
        const OtpVerifyScreen(email: 'a@x.dev'),
        auth: FakeAuthService(),
      );

      final field = tester.widget<TextField>(find.byKey(const Key('otp-code')));
      expect(field.keyboardType, TextInputType.text);
      expect(field.autocorrect, isFalse);
    });
  });

  group('Pasting the code', () {
    const code = '3f9c1a7e-58d2-4b06-9e41-c27ab0d6f135';

    void copy(WidgetTester tester, String? text) {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async => call.method == 'Clipboard.getData' && text != null
            ? {'text': text}
            : null,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
    }

    testWidgets('keeps only the code of what was copied', (tester) async {
      final auth = FakeAuthService();
      copy(tester, 'Your code: $code\n');
      await _pump(tester, const OtpVerifyScreen(email: 'a@x.dev'), auth: auth);

      await tester.tap(find.byKey(const Key('code-paste')));
      await tester.pump();
      expect(find.text(code), findsOneWidget);

      await tester.tap(find.byKey(const Key('otp-verify')));
      await tester.pump();
      expect(auth.calls, contains('verifyEmail:$code'));
    });

    testWidgets('changes nothing when nothing was copied', (tester) async {
      copy(tester, null);
      await _pump(tester, const OtpVerifyScreen(email: 'a@x.dev'));

      await tester.enterText(find.byKey(const Key('otp-code')), 'typed');
      await tester.tap(find.byKey(const Key('code-paste')));
      await tester.pump();
      expect(find.text('typed'), findsOneWidget);
    });
  });

  group('On a phone', () {
    // A phone on its side, with the keyboard open: 209 points are left.
    testWidgets(
      'the form stays above the keyboard',
      (tester) async {
        tester.view
          ..physicalSize = const Size(956, 440)
          ..devicePixelRatio = 1
          ..viewInsets = const FakeViewPadding(bottom: 209);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: authContainer(),
            child: localizedApp(const EmailSignInScreen()),
          ),
        );
        await tester.pumpAndSettle();

        for (final key in [
          'signin-email',
          'signin-password',
          'signin-submit',
        ]) {
          expect(
            tester.getBottomLeft(find.byKey(Key(key))).dy,
            lessThanOrEqualTo(440 - 209),
            reason: key,
          );
        }
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  });

  group('Forgot password (task 5.4)', () {
    testWidgets('a new password leads back to a sign-in ready to use', (
      tester,
    ) async {
      final auth = FakeAuthService();
      await _pump(tester, const EmailSignInScreen(), auth: auth);
      await tester.tap(find.byKey(const Key('signin-forgot')));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('forgot-email')), 'a@x.dev');
      await tester.tap(find.byKey(const Key('forgot-request')));
      await tester.pumpAndSettle();
      // Whether or not the account exists, the words are the same.
      expect(
        find.textContaining('If a@x.dev has an account', findRichText: true),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('forgot-resend')));
      await tester.pumpAndSettle();
      expect(find.textContaining('on its way'), findsWidgets);

      await tester.enterText(find.byKey(const Key('forgot-code')), '123456');
      await tester.enterText(
        find.byKey(const Key('forgot-new-password')),
        'short',
      );
      await tester.tap(find.byKey(const Key('forgot-reset')));
      await tester.pump();
      expect(auth.calls, isNot(contains('resetPassword:123456')));

      await tester.enterText(
        find.byKey(const Key('forgot-new-password')),
        _goodPassword,
      );
      await tester.tap(find.byKey(const Key('forgot-reset')));
      await tester.pumpAndSettle();

      expect(auth.calls, contains('resetPassword:123456'));
      expect(find.byType(EmailSignInScreen), findsOneWidget);
      expect(
        find.textContaining('Password changed.', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('a@x.dev'), findsOneWidget);
    });
  });
}
