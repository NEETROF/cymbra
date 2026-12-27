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
import 'package:music/widgets/leaderboard_text.dart';

import '../support/localized.dart';

void main() {
  Future<LeaderboardText> textIn(WidgetTester tester, String language) async {
    late LeaderboardText text;
    await tester.pumpWidget(
      localizedApp(
        locale: Locale(language),
        Builder(
          builder: (context) {
            text = LeaderboardText.of(context);
            return const SizedBox();
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    return text;
  }

  testWidgets('places, points and percentages follow the language', (
    tester,
  ) async {
    final english = await textIn(tester, 'en');
    expect([1, 2, 3, 4, 11, 12, 13, 21, 22, 103, 111].map(english.place), [
      ...['1st', '2nd', '3rd', '4th', '11th', '12th', '13th'],
      ...['21st', '22nd', '103rd', '111th'],
    ]);
    expect(english.pointsWithUnit(9.44), '9.4 pts');
    expect(english.percent(77.6), '78%');
    // Not a day: the identifier itself.
    expect(english.season('spring'), contains('spring'));

    final french = await textIn(tester, 'fr');
    expect(french.place(1), '1er');
    expect(french.placeOf(34, 212), '34e sur 212');
    expect(french.points(9.4), '9,4');
    expect(french.percent(78), matches(RegExp(r'^78\s%$')));

    expect((await textIn(tester, 'es')).place(34), '34.º');
    expect((await textIn(tester, 'it')).place(34), '34º');
  });
}
