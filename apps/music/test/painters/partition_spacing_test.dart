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

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/painters/partition_spacing.dart';
import 'package:music/painters/smufl.dart';
import 'package:music/src/rust/api/musicxml.dart' show OnsetColumn;

OnsetColumn _column(int position, double x) =>
    OnsetColumn(positionDivisions: position, minX: x);

void main() {
  group('shareAbove', () {
    test('follows the weights when every part has enough', () {
      expect(shareAbove([1, 1], [1, 3], 8), [2, 6]);
    });

    test('raises a part to its minimum and shares the rest', () {
      expect(shareAbove([4, 1, 1], [1, 1, 1], 10), [4, 3, 3]);
    });

    test('a part raised in turn takes from the others', () {
      expect(shareAbove([6, 3, 0], [1, 1, 1], 11), [6, 3, 2]);
    });

    test('reduces every minimum alike when they do not fit', () {
      expect(shareAbove([4, 2], [1, 1], 3), [2, 1]);
      expect(shareAbove([0, 0], [0, 0], 0), [0, 0]);
    });
  });

  group('BarColumns', () {
    BarColumns bar(List<OnsetColumn> columns, double width) => BarColumns(
      columns: columns,
      length: 16,
      left: 100,
      width: width,
      staffSpace: 10,
    );

    test('spaces notes by time when the bar is loose', () {
      final columns = bar([_column(0, 1), _column(8, 3), _column(16, 5)], 184);
      expect(columns.xAt(0), 110);
      expect(columns.xAt(8), closeTo(190, 1e-9));
      expect(columns.xAt(16), closeTo(270, 1e-9));
    });

    test('keeps the minimum gap and reads between columns', () {
      final columns = bar([
        _column(0, 1),
        _column(1, 5),
        _column(8, 7),
        _column(16, 9),
      ], 184);
      expect(columns.xAt(1) - columns.xAt(0), closeTo(40, 1e-9));
      expect(columns.xAt(0.5), closeTo(130, 1e-9));
      expect(columns.xAt(16), closeTo(270, 1e-9));
      expect(columns.xAt(20), columns.xAt(16));
    });

    test('stays inside a bar that is too narrow', () {
      final columns = bar([_column(0, 2), _column(8, 6), _column(16, 8.6)], 50);
      expect(columns.xAt(0), closeTo(110, 1e-9));
      expect(columns.xAt(8), closeTo(130, 1e-9));
      expect(columns.xAt(16), closeTo(143, 1e-9));
    });

    test('a bar without columns is proportional', () {
      expect(bar(const [], 184).xAt(4), closeTo(150, 1e-9));
      expect(tightestBarWidth(const []), 0);
    });
  });

  group('clearRestOffset', () {
    const glyph = Rect.fromLTRB(0, -10, 10, 10);
    int offset(RestSide side, [List<Rect> occupied = const []]) =>
        clearRestOffset(
          glyph: glyph,
          side: side,
          occupied: occupied,
          staffSpace: 10,
        );

    test('goes one space to its side, further when that is taken', () {
      expect(offset(RestSide.above), -1);
      expect(offset(RestSide.below), 1);
      expect(offset(RestSide.below, [const Rect.fromLTRB(0, -5, 10, 15)]), 3);
    });

    test('a rest of every voice stays in the middle when it can', () {
      expect(offset(RestSide.middle), 0);
      expect(offset(RestSide.middle, [const Rect.fromLTRB(0, 5, 10, 12)]), -1);
    });

    test('changes side when its own is far more crowded', () {
      expect(offset(RestSide.above, [const Rect.fromLTRB(0, -60, 10, -5)]), 1);
    });

    test('takes its side when nothing is clear', () {
      const wall = [Rect.fromLTRB(0, -500, 10, 500)];
      expect(offset(RestSide.above, wall), -1);
      expect(offset(RestSide.middle, wall), 0);
    });
  });

  test('two facing stems share what is missing within their limits', () {
    expect(shareShortening(1, 1.25, 1.25), (0.5, 0.5));
    final (flag, beam) = shareShortening(1.3, 0.4, 1.25)!;
    expect(flag, closeTo(0.4, 1e-9));
    expect(beam, closeTo(0.9, 1e-9));
    expect(shareShortening(3, 1.25, 1.25), isNull);
  });

  test('the width of a key change is the one its drawing takes', () {
    for (final (from, to) in [(3, 1), (1, 3), (2, -1), (-4, 0), (0, 5)]) {
      final drawn = Smufl.drawKeyChange(
        Canvas(ui.PictureRecorder()),
        0,
        0,
        10,
        from,
        to,
        false,
        Colors.black,
      );
      expect(Smufl.keyChangeWidth(from, to, 10), closeTo(drawn, 1e-9));
    }
  });
}
