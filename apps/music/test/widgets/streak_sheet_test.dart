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
import 'package:music/components/day_strip.dart';
import 'package:music/services/streak_service.dart';
import 'package:music/state/app_theme_choice.dart';
import 'package:music/widgets/streak_listener.dart';
import 'package:music/widgets/streak_sheet.dart';

import '../support/profile_fixture.dart';
import '../support/profile_scope.dart';

const _en = Locale('en');

/// Opens the window over a page that has the streak listener, as in the app.
Future<void> _open(
  WidgetTester tester,
  FakeStreakService service, {
  int balance = 140,
  bool online = true,
  AppThemeChoice theme = AppThemeChoice.dark,
  Size size = drawnDesktop,
}) async {
  await pumpProfilePage(
    tester,
    StreakListener(
      child: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showStreakSheet(context),
            child: const Text('open'),
          ),
        ),
      ),
    ),
    size: size,
    overrides: profileOverrides(
      locale: _en,
      streak: service,
      online: online,
      theme: theme,
      activity: drawnActivity(today: false),
      rewards: FakeRewardsService(drawnRewards(balance: balance)),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

List<StripDayState> _days(WidgetTester tester) => [
  for (final day in tester.widget<DayStrip>(find.byType(DayStrip)).days)
    day.state,
];

void main() {
  testWidgets('a streak secured today says when to come back', (tester) async {
    await _open(tester, FakeStreakService(drawnStreak));

    expect(find.text('5'), findsOneWidget);
    expect(find.text('Your record: 9 days'), findsOneWidget);
    expect(find.text('You are done for today'), findsOneWidget);
    expect(find.textContaining('to reach 6'), findsOneWidget);
    expect(_days(tester).last, StripDayState.played);

    await tester.tap(find.byKey(const Key('streak-sheet-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('streak-sheet')), findsNothing);
  });

  testWidgets('a streak not secured yet asks to play', (tester) async {
    await _open(
      tester,
      FakeStreakService(drawnStreak.copyWith(playedToday: false)),
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('streak-sheet')),
        matching: find.text('Play today to keep your 5-day streak'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('no streak yet invites to start one', (tester) async {
    await _open(tester, FakeStreakService(StreakView.none));
    expect(find.text('Play today to start a streak'), findsOneWidget);
    expect(find.text('No record yet'), findsOneWidget);
  });

  for (final (name, size) in [('phone', drawnPhone), ('large', drawnDesktop)]) {
    for (final theme in [AppThemeChoice.dark, AppThemeChoice.light]) {
      testWidgets('$name, ${theme.name}: the price is said before spending', (
        tester,
      ) async {
        final service = FakeStreakService(drawnStoppedStreak);
        await _open(tester, service, size: size, theme: theme);

        expect(tester.takeException(), isNull);
        expect(find.text('Your streak stopped yesterday'), findsOneWidget);
        expect(find.text('30 points'), findsOneWidget);
        expect(find.text('You have 140 points'), findsOneWidget);
        expect(find.text('You will have 110 left'), findsOneWidget);
        expect(_days(tester)[5], StripDayState.missed);
        expect(service.recoveries, 0);
      });
    }
  }

  testWidgets('resuming spends once and says the streak is back', (
    tester,
  ) async {
    final service = FakeStreakService(
      drawnStoppedStreak,
      recovered: drawnStreak.copyWith(current: 4),
    );
    await _open(tester, service);
    await tester.tap(find.byKey(const Key('streak-sheet-recover')));
    await tester.pumpAndSettle();

    expect(service.recoveries, 1);
    expect(find.byKey(const Key('streak-sheet')), findsNothing);
    expect(find.text('Your 4-day streak is back'), findsOneWidget);
  });

  testWidgets('a refusal is said in plain words', (tester) async {
    await _open(tester, FakeStreakService(drawnStoppedStreak));
    await tester.tap(find.byKey(const Key('streak-sheet-recover')));
    await tester.pumpAndSettle();
    expect(find.text('Your streak could not be restored'), findsOneWidget);
    expect(find.textContaining('refused'), findsNothing);
  });

  testWidgets('"not now" spends nothing and keeps the offer', (tester) async {
    final service = FakeStreakService(drawnStoppedStreak);
    await _open(tester, service);
    await tester.tap(find.byKey(const Key('streak-sheet-not-now')));
    await tester.pumpAndSettle();
    expect(service.recoveries, 0);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('streak-sheet-recover')), findsOneWidget);
  });

  testWidgets('too few points says how many are missing', (tester) async {
    final service = FakeStreakService(drawnShortStreak);
    await _open(tester, service, balance: 18);

    expect(find.text('You are 12 short'), findsOneWidget);
    expect(find.byKey(const Key('streak-sheet-recover')), findsNothing);
    await tester.tap(find.byKey(const Key('streak-sheet-understood')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('streak-sheet')), findsNothing);
    expect(service.recoveries, 0);
  });

  testWidgets('a guest is told to sign in', (tester) async {
    await _open(tester, FakeStreakService(StreakView.none), online: false);
    expect(find.byKey(const Key('streak-sheet-guest')), findsOneWidget);
    expect(find.byType(DayStrip), findsNothing);
  });
}
