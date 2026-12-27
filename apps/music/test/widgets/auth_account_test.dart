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
import 'package:music/screens/auth/handle_onboarding_screen.dart';
import 'package:music/services/auth_service.dart';
import 'package:music/services/token_store.dart';
import 'package:music/state/session_notifier.dart';
import 'package:music/state/session_state.dart';

import '../support/auth_fakes.dart';
import '../support/auth_harness.dart';
import '../support/localized.dart';

const _tokens = StoredTokens(accessToken: 'a', refreshToken: 'r');

void main() {
  group('Handle onboarding (task 7.2/7.5)', () {
    Future<ProviderContainer> pumpOnboarding(
      WidgetTester tester,
      FakeAccountService account,
    ) async {
      final c = authContainer(
        store: FakeTokenStore(tokens: _tokens),
        account: account,
      );
      c.read(sessionNotifierProvider);
      await tester.runAsync(() => pumpEventQueue());
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: localizedApp(const HandleOnboardingScreen()),
        ),
      );
      await tester.pump();
      return c;
    }

    testWidgets('rejects an invalid format', (tester) async {
      await pumpOnboarding(
        tester,
        FakeAccountService(account: fakeAccount(handle: null)),
      );
      await tester.enterText(find.byKey(const Key('handle-field')), 'bad name');
      await tester.pump();
      expect(find.textContaining('letters or numbers only'), findsOneWidget);
    });

    testWidgets('reports a taken handle', (tester) async {
      await pumpOnboarding(
        tester,
        FakeAccountService(
          account: fakeAccount(handle: null),
          takenHandles: {'taken'},
        ),
      );
      await tester.enterText(find.byKey(const Key('handle-field')), 'taken');
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();
      expect(find.textContaining('is taken'), findsOneWidget);
    });

    testWidgets('commits an available handle and updates the session', (
      tester,
    ) async {
      final account = FakeAccountService(account: fakeAccount(handle: null));
      final c = await pumpOnboarding(tester, account);

      await tester.enterText(find.byKey(const Key('handle-field')), 'alice');
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();
      await tester.tap(find.byKey(const Key('handle-commit')));
      await tester.pump();
      await tester.pump();

      expect(account.account?.handle, 'alice');
      final session = c.read(sessionNotifierProvider);
      expect(session, isA<SessionAuthenticated>());
      expect(session.needsHandle, isFalse);
    });

    testWidgets('treats a write-time conflict as "pick another"', (
      tester,
    ) async {
      await pumpOnboarding(
        tester,
        FakeAccountService(
          account: fakeAccount(handle: null),
          updateError: const AuthException(AuthError.alreadyExists),
        ),
      );
      await tester.enterText(find.byKey(const Key('handle-field')), 'alice');
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();
      await tester.tap(find.byKey(const Key('handle-commit')));
      await tester.pump();
      await tester.pump();

      expect(find.textContaining('is taken'), findsOneWidget);
    });

    testWidgets('offers an escape even with no valid handle entered', (
      tester,
    ) async {
      await pumpOnboarding(
        tester,
        FakeAccountService(account: fakeAccount(handle: null)),
      );
      // Continue is disabled (empty field) but the escape is still available.
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('handle-commit')))
            .onPressed,
        isNull,
      );
      expect(find.byKey(const Key('handle-abandon')), findsOneWidget);
    });

    testWidgets('escape discards a brand-new account and returns to entry', (
      tester,
    ) async {
      final account = FakeAccountService(account: fakeAccount(handle: null));
      final c = await pumpOnboarding(tester, account);

      await tester.tap(find.byKey(const Key('handle-abandon')));
      await tester.pump();
      await tester.pump();

      expect(account.calls, contains('deleteAccount'));
      expect(c.read(sessionNotifierProvider), isA<SessionUnauthenticated>());
    });
  });
}
