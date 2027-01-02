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

const _phone = Size(956, 440);
const _wide = Size(1400, 900);

/// What [PieceHeading] writes in a bar [width] wide, at the text size [scale].
Future<List<String>> _texts(
  WidgetTester t,
  double width, {
  double scale = 1.3,
  String about = 'Johann Sebastian Bach',
  String detail = 'bar 10 of 41',
  String short = '',
  String title = 'Prelude No. 10',
  double height = 72,
  Size window = _wide,
}) async {
  await t.pumpWidget(
    localizedApp(
      MediaQuery(
        data: MediaQueryData(
          size: window,
          textScaler: TextScaler.linear(scale),
        ),
        child: Center(
          child: SizedBox(
            width: width,
            height: height,
            child: PieceHeading(
              title: title,
              about: about,
              detail: detail,
              shortDetail: short,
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

  testWidgets('at the drawn size too, and figures replace the words', (
    t,
  ) async {
    Future<String> under(double width) async =>
        (await _texts(t, width, scale: 1, short: '10 / 41')).last;
    expect(await under(400), 'Johann Sebastian Bach · bar 10 of 41');
    expect(await under(200), 'Bar 10 of 41');
    expect(await under(70), '10 / 41');
    // Never cut: "10 / 4…" would be another bar.
    expect(await _texts(t, 40, scale: 1, short: '10 / 41'), hasLength(1));

    final semantics = t.ensureSemantics();
    await under(70);
    expect(find.bySemanticsLabel('Bar 10 of 41'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('words alone may end in dots at the drawn size', (t) async {
    const composer = 'Johann Sebastian Bach';
    Future<String> under(String about, String detail) async =>
        (await _texts(t, 90, scale: 1, about: about, detail: detail)).last;
    expect(await under('', composer), composer);
    expect(await under(composer, ''), composer);
  });

  testWidgets('a title is never cut inside its number, and is read whole', (
    t,
  ) async {
    final seen = <String>{};
    // In a bar too low for two lines.
    for (var width = 60.0; width < 220; width += 4) {
      seen.add((await _texts(t, width, height: 44, window: _phone)).first);
    }
    expect(seen, contains('Prelude No. 10'));
    expect(seen, contains('Prelude No.…'));
    expect(seen, isNot(contains('Prelude No. 1…')));

    final semantics = t.ensureSemantics();
    await _texts(t, 100);
    expect(find.bySemanticsLabel('Prelude No. 10'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a long title takes two lines, and the bar number stays', (
    t,
  ) async {
    const title = '12 Variations sur « Ah ! vous dirai-je, maman », K. 265';
    Text written() => t.widget<Text>(find.byType(Text).first);

    // The bars of a phone, of a small tablet and of a computer.
    for (final (window, height, width, size) in [
      (_phone, 54.0, 260.0, 14.0),
      (_wide, 56.0, 260.0, 14.0),
      (_wide, 72.0, 300.0, 17.0),
    ]) {
      final texts = await _texts(
        t,
        width,
        scale: 1,
        title: title,
        height: height,
        window: window,
      );
      expect(texts.first.replaceAll('\u00a0', ' '), title);
      expect(texts.last, endsWith('ar 10 of 41'));
      expect(written().maxLines, 2);
      expect(written().style!.fontSize, size);
    }

    final cut = await _texts(
      t,
      134,
      scale: 1,
      title: title,
      height: 54,
      window: _phone,
    );
    expect(cut.first, endsWith('…'));
    expect(cut.first, startsWith('12 Variations sur «\u00a0Ah'));

    await _texts(t, 900, scale: 1, title: title);
    expect(written().maxLines, 1);
    expect(written().style!.fontSize, 20);

    final semantics = t.ensureSemantics();
    await _texts(t, 134, title: title);
    expect(find.bySemanticsLabel(title), findsOneWidget);
    semantics.dispose();
  });
}
