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

import 'package:flutter_test/flutter_test.dart';
import 'package:music/notation/opening_notes.dart';

void main() {
  test('reads the head of the staff, the bars and the notes', () {
    final opening = OpeningNotes.tryParse(
      '1 G2 1 3/4 D5/4 G4/8 A4/8 B4/8 C5/8 | D5/4 G4/4. r/8',
    )!;
    expect(opening.clef, OpeningClef.treble);
    expect(opening.clefLine, 2);
    expect(opening.keyFifths, 1);
    expect((opening.beats, opening.beatType), (3, 4));
    expect(opening.barQuarters, 3);
    final bars = opening.voices.single;
    expect(bars.map((b) => b.length), [5, 3]);
    expect(bars.first.first.notes.single.degree, 5 * 7 + 1);
    expect(bars.first.fold(0.0, (sum, e) => sum + e.quarters), 3);
    expect(bars.last[1].dots, 1);
    expect(bars.last[2].isRest, isTrue);
  });

  test('reads accidentals, tuplets, long values and a silent bar', () {
    final opening = OpeningNotes.tryParse(
      '1 F4 -2 4/4 F##3/8~3:2 Gbb3/8~3:2 Bn2/8~3:2 C#3/2. | R | Db3/0',
    )!;
    expect(opening.clef, OpeningClef.bass);
    final [first, silent, last] = opening.voices.single;
    expect(first.map((e) => e.notes.single.accidental), ['##', 'bb', 'n', '#']);
    expect(first.first.quarters, closeTo(1 / 3, 1e-9));
    expect(silent.single.fillsBar, isTrue);
    expect(last.single.quarters, 8);
  });

  test('reads both voices of a drum bar, with their heads', () {
    final opening = OpeningNotes.tryParse(
      '1 P 0 4/4 G5x/8 C5+G5o/8 & F4/4 r/2',
    )!;
    expect(opening.isDrums, isTrue);
    expect(opening.voices, hasLength(2));
    final chord = opening.voices.first.single.last;
    expect(chord.notes.map((n) => n.head), [
      OpeningHead.oval,
      OpeningHead.openCross,
    ]);
    expect(
      opening.voices.first.single.first.notes.single.head,
      OpeningHead.cross,
    );
  });

  test('a compound beat is dotted', () {
    double beat(String metre) =>
        OpeningNotes.tryParse('1 G2 0 $metre C5/8')!.beatQuarters;
    expect(beat('4/4'), 1);
    expect(beat('3/8'), 1.5);
    expect(beat('12/8'), 1.5);
    expect(beat('2/2'), 2);
  });

  // The card is the plain one for each of these, never a wrong opening.
  for (final (why, text) in const [
    ('absent', null),
    ('empty', ''),
    ('a later version', '2 G2 0 4/4 C5/4'),
    ('no note', '1 G2 0 4/4'),
    ('rests only', '1 G2 0 4/4 r/4 r/2.'),
    ('an unknown clef', '1 H2 0 4/4 C5/4'),
    ('a clef off the staff', '1 G7 0 4/4 C5/4'),
    ('an unknown key', '1 G2 9 4/4 C5/4'),
    ('no metre', '1 G2 0 C C5/4'),
    ('a metre of nothing', '1 G2 0 0/4 C5/4'),
    ('an unknown value', '1 G2 0 4/4 C5/3'),
    ('an unknown step', '1 G2 0 4/4 H5/4'),
    ('no value', '1 G2 0 4/4 C5'),
    ('a tuplet of nothing', '1 G2 0 4/4 C5/8~0:2'),
    ('an empty bar', '1 G2 0 4/4 C5/4 | | C5/4'),
    ('two voices on a piano staff', '1 G2 0 4/4 C5/4 & C4/4'),
    ('three drum voices', '1 P 0 4/4 G5x/4 & F4/4 & C5/4'),
  ]) {
    test('reads nothing from a text with $why', () {
      expect(OpeningNotes.tryParse(text), isNull);
    });
  }

  test('a staff without notes keeps the metre when it is known', () {
    final known = OpeningNotes.plain(drums: true, timeSignature: '6/8');
    expect(known.hasNotes, isFalse);
    expect(known.isDrums, isTrue);
    expect((known.beats, known.beatType), (6, 8));
    for (final unknown in [null, '', '/']) {
      final plain = OpeningNotes.plain(drums: false, timeSignature: unknown);
      expect(plain.clef, OpeningClef.treble);
      expect(plain.beatType, 0);
      expect(plain.barQuarters, 0);
      expect(plain.beatQuarters, 1);
    }
  });
}
