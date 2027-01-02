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
import 'package:music/services/preferences_service.dart';
import 'package:music/state/coaching_notifier.dart';
import 'package:music/widgets/coach_mark.dart';

import '../support/localized.dart';
import '../support/prefs_fakes.dart';

void main() {
  group('one-time inline hint', () {
    Future<ProviderContainer> pumpHint(
      WidgetTester tester,
      FakePreferencesService prefs,
    ) async {
      final container = ProviderContainer(
        overrides: [preferencesServiceProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: localizedApp(
            const Scaffold(body: CoachHintCallout(hint: CoachHint.rewards)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return container;
    }

    testWidgets('shows once, then never again after dismissal', (tester) async {
      final prefs = FakePreferencesService();
      await pumpHint(tester, prefs);

      expect(find.byKey(const Key('coach-hint-rewards')), findsOneWidget);
      expect(find.text('Points, badges and rewards'), findsOneWidget);

      await tester.tap(find.byKey(const Key('coach-hint-dismiss-rewards')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('coach-hint-rewards')), findsNothing);
      expect(prefs.store[CoachHint.rewards.prefsKey], 'true');
    });

    testWidgets('a returning user never sees it', (tester) async {
      await pumpHint(
        tester,
        FakePreferencesService({CoachHint.rewards.prefsKey: 'true'}),
      );
      expect(find.byKey(const Key('coach-hint-rewards')), findsNothing);
    });
  });
}
