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
import 'package:music/state/app_area.dart';
import 'package:music/state/instrument_context.dart';
import 'package:music/state/leaderboard.dart';
import 'package:music/widgets/global_standing_section.dart';

import '../support/community_samples.dart';
import '../support/global_leaderboard_fakes.dart';

Future<void> _show(
  WidgetTester tester,
  FakeGlobalLeaderboardService service, {
  AppInstrument instrument = AppInstrument.keyboard,
}) async {
  DrawnFormat.tablet.applyTo(tester);
  await tester.pumpWidget(
    inContainer(
      communityContainer(service, instrument: instrument),
      const Center(
        child: SizedBox(
          width: 372,
          height: 154,
          child: GlobalStandingSection(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  // The server returns the caller their own rank among the PUBLIC entries even
  // when they are private, so the card is the same for them: nothing listed,
  // and a place all the same.
  testWidgets('shows the player\'s place in the season', (tester) async {
    final service = serviceWith(sampleBoard(const [], own: (34, 9.4)));
    await _show(tester, service);
    expect(find.text('34th of 212'), findsOneWidget);
    expect(find.text('Season ranking, free play'), findsOneWidget);
    expect(service.requests, [(LeaderboardMode.tempo, '')]);
    expect(service.instruments, [AppInstrument.keyboard]);
  });

  testWidgets('follows the instrument', (tester) async {
    final service = serviceWith(sampleBoard(const [], own: (34, 9.4)));
    await _show(tester, service, instrument: AppInstrument.drums);
    expect(service.instruments, [AppInstrument.drums]);
    expect(find.text('No place yet'), findsOneWidget);
  });

  testWidgets('leads to the Community area', (tester) async {
    await _show(tester, serviceWith(drawnSeason));
    final area = ProviderScope.containerOf(
      tester.element(find.byType(GlobalStandingSection)),
    ).listen(currentAreaProvider, (_, _) {});
    await tester.tap(find.byKey(const Key('global-standing-open')));
    await tester.pumpAndSettle();
    expect(area.read(), AppArea.community);
    // The area itself, not a second one over the profile.
    expect(find.byType(GlobalStandingSection), findsOneWidget);
  });

  testWidgets('a failed read leaves the profile quiet', (tester) async {
    await _show(tester, FakeGlobalLeaderboardService(fail: true));
    // The way to the rankings stays; no place and no raw error text.
    expect(find.text('Community'), findsOneWidget);
    expect(find.textContaining(' of '), findsNothing);
    expect(find.textContaining('Exception'), findsNothing);
  });
}
