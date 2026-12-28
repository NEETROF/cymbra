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
import 'package:music/components/piece_heading.dart';

import '../support/localized.dart';

/// What [PieceHeading] writes in a bar [width] wide, with larger text.
Future<List<String>> _texts(WidgetTester t, double width) async {
  await t.pumpWidget(
    localizedApp(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(1400, 900),
          textScaler: TextScaler.linear(1.3),
        ),
        child: Center(
          child: SizedBox(
            width: width,
            height: 72,
            child: const PieceHeading(
              title: 'Prelude No. 10',
              about: 'Johann Sebastian Bach',
              detail: 'bar 10 of 41',
            ),
          ),
        ),
      ),
    ),
  );
  expect(t.takeException(), isNull);
  return [for (final w in t.widgetList<Text>(find.byType(Text))) w.data!];
}

void main() {
  testWidgets('with larger text, the composer leaves before the bar number', (
    t,
  ) async {
    const place = 'bar 10 of 41';
    expect(await _texts(t, 500), [
      'Prelude No. 10',
      'Johann Sebastian Bach · $place',
    ]);
    // It then begins the line.
    expect((await _texts(t, 200)).last, 'Bar 10 of 41');
    // Written smaller, then not at all rather than cut.
    expect((await _texts(t, 90)).last, 'Bar 10 of 41');
    expect(await _texts(t, 60), hasLength(1));
  });

  testWidgets('a title is never cut inside its number, and is read whole', (
    t,
  ) async {
    final seen = <String>{};
    for (var width = 60.0; width < 220; width += 4) {
      seen.add((await _texts(t, width)).first);
    }
    expect(seen, contains('Prelude No. 10'));
    expect(seen, contains('Prelude No.…'));
    expect(seen, isNot(contains('Prelude No. 1…')));

    final semantics = t.ensureSemantics();
    await _texts(t, 100);
    expect(find.bySemanticsLabel('Prelude No. 10'), findsOneWidget);
    semantics.dispose();
  });
}
