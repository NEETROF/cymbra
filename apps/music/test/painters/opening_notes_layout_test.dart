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

import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:music/notation/opening_notes.dart';
import 'package:music/painters/opening_notes_layout.dart';

const _tile = Size(231, 146);

OpeningLayout _layOut(String text, {Size size = _tile, double space = 8.2}) =>
    layOutOpening(OpeningNotes.tryParse(text)!, size, space);

List<int> _groups(OpeningLayout layout, [int voice = 0]) => [
  for (final g in layout.voices[voice].groups) g.events.length,
];

void main() {
  group('what fits', () {
    const elise =
        '1 G2 0 3/8 E5/16 D#5/16 | E5/16 D#5/16 E5/16 B4/16 Dn5/16 C5/16 '
        '| A4/16 C4/16 E4/16 A4/16 B4/16 E4/16';

    test('whole bars, closed by a bar line when others are left out', () {
      final narrow = _layOut(elise);
      expect(narrow.voices.single.events, hasLength(8));
      expect(narrow.barlines, hasLength(2));
      final wide = _layOut(elise, size: const Size(348, 178), space: 10);
      expect(wide.voices.single.events, hasLength(14));
      expect(wide.barlines, hasLength(2));
    });

    test('a first bar too long is cut at a beat', () {
      final layout = _layOut(
        '1 G2 0 4/4 ${List.filled(16, 'C5/16').join(' ')}',
        size: const Size(150, 100),
      );
      expect(layout.voices.single.events.length % 4, 0);
      expect(layout.voices.single.events.length, lessThan(16));
      expect(layout.barlines, isEmpty);
    });

    test('a first beat too long is cut at a note', () {
      final layout = _layOut(
        '1 G2 0 4/4 ${List.filled(8, 'C5/32').join(' ')} C5/2.',
        size: const Size(120, 100),
      );
      expect(layout.voices.single.events, isNotEmpty);
      expect(layout.voices.single.events.length, lessThan(8));
    });

    // The small papers of the phone home, 107 and 200 wide as drawn.
    for (final width in const [107.0, 200.0]) {
      test('three signs and no more on a small paper of $width', () {
        for (final (text, notes, barlines) in const [
          ('3/4 r/4 F5/4 A5/4 | G5/4 F5/4 C5/4', 3, 0),
          ('4/4 C4/4 D4/4 E4/4 C4/4 | C4/4 D4/4 E4/4 C4/4', 3, 0),
          ('4/4 E4/4 E4/4 F4/4 G4/4 | G4/4 F4/4 E4/4 D4/4', 3, 0),
          ('2/4 C5/4 C5/4 | G5/4 G5/4 | A5/4 A5/4', 2, 1),
          ('3/4 D5/4 G4/8 A4/8 B4/8 C5/8 | D5/4 G4/4 G4/4', 5, 1),
          ('4/4 C5/1 | D5/1 | E5/1', 2, 1),
          ('4/4 r/4 r/4 r/4 C5/4', 4, 0),
        ]) {
          final layout = layOutOpening(
            OpeningNotes.tryParse('1 G2 0 $text')!,
            Size(width, 44),
            4.4,
            atMost: 3,
          );
          final events = layout.voices.single.events;
          expect(events, hasLength(notes), reason: text);
          expect(layout.barlines, hasLength(barlines), reason: text);
          for (var i = 1; i < events.length; i++) {
            expect(
              events[i].x - events[i - 1].x,
              greaterThan(layout.space * 2),
              reason: text,
            );
          }
        }
      });
    }

    test('fast notes too long for a small paper are cut, never squeezed', () {
      final layout = layOutOpening(
        OpeningNotes.tryParse(
          '1 G2 0 4/4 ${List.filled(32, 'C5/32').join(' ')}',
        )!,
        const Size(107, 44),
        4.4,
        atMost: 3,
      );
      final events = layout.voices.single.events;
      expect(events.length, inExclusiveRange(1, 8));
      expect(events[1].x - events[0].x, greaterThan(layout.space * 2));
    });

    test('nothing at all on a paper too narrow', () {
      const size = Size(60, 60);
      expect(_layOut('1 G2 7 4/4 C5/4', size: size).voices, isEmpty);
      expect(
        _layOut('1 P 0 4/4 C5/4', size: const Size(30, 60)).voices,
        isEmpty,
      );
    });

    test('drums are cut at a beat too, in both voices', () {
      final layout = _layOut(
        '1 P 0 4/4 ${List.filled(16, 'G5x/16').join(' ')} '
        '& F4/4 F4/4 F4/4 F4/4',
        size: const Size(130, 100),
      );
      final hands = layout.voices.first.events.length;
      expect(hands, inExclusiveRange(0, 16));
      expect(hands % 4, 0);
      expect(layout.voices.last.events, hasLength(hands ~/ 4));
    });

    test('every sign stays on the paper, however high or low', () {
      for (final text in const [
        '1 G2 0 4/4 C8/4 D8/4 E8/4 F8/4',
        '1 G2 0 4/4 C2/4 D2/4 E2/4 F2/4',
        '1 G2 0 4/4 C8/4 C2/4 C8/4 C2/4',
      ]) {
        const size = Size(146, 68);
        final layout = _layOut(text, size: size, space: 4.7);
        for (final e in layout.voices.single.events) {
          final y = layout.top + e.highest * layout.space;
          expect(y, inInclusiveRange(0, size.height), reason: text);
          expect(e.x, inInclusiveRange(layout.timeX, layout.right));
        }
        for (final g in layout.voices.single.groups) {
          final y = layout.top + g.stemEnd * layout.space;
          expect(y, inInclusiveRange(0, size.height), reason: text);
        }
      }
    });
  });

  group('beams', () {
    test('sixteenths by beat, plain eighths by half bar', () {
      expect(
        _groups(_layOut('1 G2 0 2/4 ${List.filled(8, 'C5/16').join(' ')}')),
        [4, 4],
      );
      expect(
        _groups(_layOut('1 G2 0 4/4 ${List.filled(8, 'C5/8').join(' ')}')),
        [4, 4],
      );
      expect(_groups(_layOut('1 G2 1 3/4 D5/4 G4/8 A4/8 B4/8 C5/8')), [1, 4]);
      expect(
        _groups(_layOut('1 G2 0 6/8 ${List.filled(6, 'C5/8').join(' ')}')),
        [3, 3],
      );
    });

    test('a rest and a long note break them', () {
      expect(_groups(_layOut('1 G2 0 4/4 C5/8 r/8 C5/8 C5/8 C5/2')), [1, 2, 1]);
    });

    test('a pick-up ends with its bar', () {
      // Three eighths before the bar line: one, then a beat of two.
      expect(_groups(_layOut('1 G2 0 4/4 C5/16 C5/16 C5/8 C5/8 | C5/1')), [
        2,
        2,
      ]);
    });

    test('a whole note has no stem', () {
      final layout = _layOut('1 G2 0 4/4 C5/1 | C5/2 C5/2');
      expect(_groups(layout), [1, 1]);
    });

    test('flags and beams follow the value', () {
      expect([4, 8, 16, 32, 64, 128].map(beamCount), [0, 1, 2, 3, 4, 5]);
    });
  });

  test('stems go down from the upper half of the staff', () {
    final groups = _layOut('1 G2 0 2/4 E5/4 F4/4').voices.single.groups;
    expect(groups.map((g) => g.up), [false, true]);
  });

  group('tuplets', () {
    test('one number each, without a bracket under their own beam', () {
      final tuplets = _layOut(
        '1 G2 0 2/4 C5/8~3:2 D5/8~3:2 E5/8~3:2 C5/8~3:2 D5/8~3:2 E5/8~3:2',
      ).voices.single.tuplets;
      expect(tuplets.map((t) => (t.number, t.beamed)), [(3, true), (3, true)]);
    });

    test('a bracket when the notes have no beam', () {
      final tuplet = _layOut(
        '1 G2 0 2/4 C4/4~3:2 D4/4~3:2 E4/4~3:2',
      ).voices.single.tuplets.single;
      expect(tuplet.beamed, isFalse);
      expect(tuplet.above, isTrue);
    });

    test('a mixed one counts its shortest note', () {
      final tuplets = _layOut(
        '1 G2 0 2/4 C5/4~3:2 D5/8~3:2 C5/4',
      ).voices.single.tuplets;
      expect(tuplets, hasLength(1));
    });
  });

  group('drums', () {
    test('two bars are told apart by a line, in both voices', () {
      final layout = _layOut(
        '1 P 0 2/4 G5x/4 C5+G5x/4 | G5x/4 C5+G5x/4 & F4/4 r/4 | F4/4 r/4',
      );
      final [hands, feet] = layout.voices;
      expect(hands.events, hasLength(4));
      expect(feet.events, hasLength(2));
      final line = layout.barlines.single;
      expect(line, greaterThan(hands.events[1].x));
      expect(line, lessThan(hands.events[2].x));
      expect(feet.events.last.x, hands.events[2].x);
    });

    test('hands and feet share a column, stems on their own side', () {
      final layout = _layOut(
        '1 P 0 4/4 G5x/4 C5+G5x/4 G5x/4 G5o/4 & F4/4 r/4 F4/4 r/4',
      );
      final [hands, feet] = layout.voices;
      expect(feet.events, hasLength(2), reason: 'no rests for the feet');
      expect(feet.events.first.x, hands.events.first.x);
      expect(feet.events.last.x, hands.events[2].x);
      expect(hands.groups.every((g) => g.up), isTrue);
      expect(feet.groups.every((g) => !g.up), isTrue);
      expect(
        openMarkY(hands, hands.events.last),
        lessThan(hands.groups.last.stemEnd),
      );
    });

    test('in one voice the bass drum keeps the colour of the feet', () {
      final layout = _layOut('1 P 0 4/4 F4+G5x/4 C5/4 r/2');
      final [kick, snare, _] = layout.voices.single.events;
      expect(kick.event.notes.first.degree <= kick.leftUpTo, isTrue);
      expect(kick.event.notes.last.degree <= kick.leftUpTo, isFalse);
      expect(snare.event.notes.single.degree <= snare.leftUpTo, isFalse);
    });
  });

  test('the key signature follows the clef', () {
    int shift(String clef) =>
        OpeningNotes.tryParse('1 $clef 1 4/4 C4/4')!.keyShift;
    expect(shift('G2'), 0);
    expect(shift('F4'), -2);
    expect(shift('C3'), -1);
    expect(shift('C4'), 1);
  });

  test('shared widths respect the minimums, or say they cannot', () {
    expect(shareWidth([(weight: 1, min: 40), (weight: 1, min: 1)], 60), [
      40,
      20,
    ]);
    expect(shareWidth([(weight: 1, min: 40)], 30), isNull);
  });
}
