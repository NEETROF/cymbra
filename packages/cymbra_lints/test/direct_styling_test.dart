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

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:cymbra_lints/src/direct_styling.dart';
import 'package:cymbra_lints/src/exceptions.dart';
import 'package:test/test.dart';

List<String> stylings(String expression, {String above = ''}) {
  final source = 'final a =\n$above\n$expression;';
  return [
    for (final finding in findDirectStyling(
      parseString(content: source).unit,
      source,
    ))
      finding.what,
  ];
}

void main() {
  group('styling written directly', () {
    const cases = {
      'Color(0xFF15121B)': 'Color',
      'const Color.fromARGB(1, 2, 3, 4)': 'Color',
      'Colors.red': 'Colors.red',
      'CymbraColors.primary.withValues(alpha: .5)': 'CymbraColors.primary',
      'const TextStyle(fontSize: 12)': 'TextStyle',
      'style.copyWith(fontWeight: weight)': 'A text style',
      'BorderRadius.circular(12)': 'BorderRadius',
      'const BorderRadius.all(Radius.circular(12))': 'BorderRadius',
      'const StadiumBorder()': 'StadiumBorder',
      'FilledButton.styleFrom(elevation: 2)': 'FilledButton.styleFrom',
    };
    cases.forEach((expression, what) {
      test(expression, () => expect(stylings(expression), [what]));
    });

    test('counts once with what it contains', () {
      expect(
        stylings('BoxDecoration(color: Colors.red, borderRadius: radius)'),
        ['BoxDecoration'],
      );
    });
  });

  group('allowed in a screen', () {
    for (final expression in [
      'context.tokens.accent',
      'context.type.title(TitleSize.s24)',
      'state.copyWith(name: name)',
      'Colors.transparent',
      'FilledButton(onPressed: play, child: Text(label))',
    ]) {
      test(expression, () => expect(stylings(expression), isEmpty));
    }
  });

  group('exceptions', () {
    const reason = '// ignore: direct_styling, the brand of another company';

    test('covers the next line only', () {
      expect(stylings('Colors.red', above: reason), isEmpty);
      expect(stylings('[\nColors.red]', above: reason), hasLength(1));
    });

    test('covers a whole file', () {
      const all = '// ignore_for_file: direct_styling, a picture, not a screen';
      expect(stylings('[\n\nColors.red]', above: all), isEmpty);
    });

    test('of another rule changes nothing', () {
      expect(stylings('Colors.red', above: '// ignore: dead_code'), [
        'Colors.red',
      ]);
      expect(readExceptions('// ignore: dead_code'), isEmpty);
    });

    test('must say why', () {
      bool hasReason(String comment) =>
          readExceptions(comment).single.hasReason;
      expect(hasReason(reason), isTrue);
      expect(hasReason('// ignore: direct_styling'), isFalse);
      expect(hasReason('// ignore: direct_styling, dead_code'), isFalse);
    });
  });

  test('styling belongs to the theme, the components and the painters', () {
    expect(isScreenCode('lib/screens/home_screen.dart'), isTrue);
    expect(isScreenCode('lib/widgets/card.dart'), isTrue);
    for (final file in [
      'lib/theme/app_theme.dart',
      'lib/components/chips.dart',
      'lib/painters/staff_painter.dart',
      'lib/src/rust/api.dart',
      'lib/state/player.g.dart',
      'test/some_test.dart',
    ]) {
      expect(isScreenCode(file), isFalse, reason: file);
    }
  });
}
