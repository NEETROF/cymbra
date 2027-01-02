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
import 'package:music/painters/beam_groups.dart';
import 'package:music/painters/smufl.dart';

void main() {
  /// "level: from-to" for a full beam, "level: from>to" for a stub.
  List<String> spans(List<int> counts, {bool Function(int)? struck}) => [
    for (final s in beamSpansOf(counts, struckWithPrevious: struck))
      '${s.level}: ${s.from}${s.stub ? '>' : '-'}${s.to}',
  ];

  test('a note takes as many beams as its value asks for', () {
    int of(String? type, [double? quarters]) =>
        beamCountOf(type, quarters: quarters);
    expect(
      [
        for (final t in ['quarter', 'eighth', '16th', '32nd', '64th', '128th'])
          of(t),
      ],
      [0, 1, 2, 3, 4, 5],
    );
    // The written type wins over the length.
    expect(of('eighth', .1), 1);
    expect(
      [
        for (final q in [1.0, .5, .25, .125, .0625, .03125]) of(null, q),
      ],
      [0, 1, 2, 3, 4, 5],
    );
    // A dotted eighth, a sixteenth of a triplet.
    expect(of(null, .75), 0);
    expect(of(null, 1 / 6), 2);
    expect(of(null), 0);
  });

  test('a run of equal notes has one full beam per level', () {
    expect(spans([1, 1, 1]), ['0: 0-2']);
    expect(spans([2, 2, 2]), ['0: 0-2', '1: 0-2']);
    expect(spans([3, 3, 3, 3]), ['0: 0-3', '1: 0-3', '2: 0-3']);
    expect(spans([4, 4]), ['0: 0-1', '1: 0-1', '2: 0-1', '3: 0-1']);
  });

  test('a short note alone gets a stub towards its neighbour', () {
    // Dotted eighth and sixteenth, both ways round.
    expect(spans([1, 2]), ['0: 0-1', '1: 1>0']);
    expect(spans([2, 1]), ['0: 0-1', '1: 0>1']);
    expect(spans([1, 3]), ['0: 0-1', '1: 1>0', '2: 1>0']);
  });

  test('each level runs over the notes that have it', () {
    expect(spans([1, 2, 3, 3]), ['0: 0-3', '1: 1-3', '2: 2-3']);
    expect(spans([2, 2, 1, 2, 2]), ['0: 0-4', '1: 0-1', '1: 3-4']);
  });

  test('the notes struck together share one stem', () {
    // A sixteenth of two pieces between eighths of a drum part.
    bool struck(int i) => i == 2;
    expect(spans([1, 2, 2, 1], struck: struck), ['0: 0-3', '1: 1>0']);
    expect(spans([2, 2], struck: (_) => true), isEmpty);
  });

  test('a stub is one space long, less when its neighbour is close', () {
    const stub = (level: 1, from: 1, to: 0, stub: true);
    expect(beamEdges(stub, [0, 100], 10), (90.0, 100.0));
    expect(beamEdges(stub, [92, 100], 10), (96.0, 100.0));
    const first = (level: 1, from: 0, to: 1, stub: true);
    expect(beamEdges(first, [0, 100], 10), (0.0, 10.0));
    const whole = (level: 1, from: 0, to: 1, stub: false);
    expect(beamEdges(whole, [0, 100], 10), (0.0, 100.0));
  });

  test('the beams past the first one take one step each', () {
    expect(
      [for (var n = 0; n < 5; n++) beamDepth(n)],
      [0, 0, beamStep, 2 * beamStep, 3 * beamStep],
    );
  });

  test('a lone note has the flag of its value', () {
    expect(Smufl.flag(0, up: true), isNull);
    expect(Smufl.flag(1, up: true), Smufl.flag8thUp);
    expect(Smufl.flag(2, up: false), Smufl.flag16thDown);
    expect(Smufl.flag(3, up: true), Smufl.flag32ndUp);
    expect(Smufl.flag(4, up: true), '\u{E246}');
    expect(Smufl.flag(4, up: false), '\u{E247}');
    // They leave the end of the stem from the third one on.
    expect(Smufl.flagOvershoot(2), 0);
    expect(Smufl.flagOvershoot(3), greaterThan(0));
  });
}
