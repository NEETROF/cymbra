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
import 'package:flutter/widgets.dart';
import 'package:music/painters/drum_highway_painter.dart';
import 'package:music/painters/drum_kit_art.dart';
import 'package:music/state/drum_kit.dart';
import 'package:music/state/player_data.dart';

List<DrumLane> _lanes(List<int> pieces) => deriveDrumLanes([
  for (final gm in pieces) TimedNote(pitch: gm, startMs: 0, durationMs: 100),
]);

DrumKitArt _art(List<int> pieces, Size size) => DrumKitArt(
  lanes: _lanes(pieces),
  size: size,
  top: size.height - DrumKitArt.bandFor(size),
);

void main() {
  const small = [42, 38, 49];
  const large = [42, 38, 50, 48, 45, 43, 49];
  const desktop = Size(1440, 828), phone = Size(832, 386);
  // The view under the bar of a small tablet held upright, a narrow window.
  const upright = Size(744, 985), narrow = Size(640, 652);
  const four = [42, 38, 49, 51];

  for (final (name, pieces, size) in [
    ('small kit', small, desktop),
    ('small kit on a phone', small, phone),
    ('large kit', large, desktop),
    ('large kit on a phone', large, phone),
    ('small kit on an upright tablet', small, upright),
    ('four pieces on an upright tablet', four, upright),
    ('large kit on an upright tablet', large, upright),
    ('small kit in a narrow window', small, narrow),
    ('large kit in a narrow window', large, narrow),
  ]) {
    test('$name: every piece is in view and answers its own touch', () {
      final art = _art(pieces, size);
      for (var i = 0; i < art.lanes.length; i++) {
        final rect = art.pieceRect(i);
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(size.width));
        expect(rect.height, greaterThanOrEqualTo(43.9));
        expect(art.hitTest(rect.center), i);
        if (i > 0) expect(art.centreXOf(i), greaterThan(art.centreXOf(i - 1)));
      }
      expect(
        art.hitTest(Offset(art.kickRect.center.dx, size.height - 4)),
        kPedalSurface,
      );
      // Above the kit the notes fall: nothing is struck there.
      expect(art.hitTest(Offset(size.width / 2, art.top - 1)), isNull);
    });
  }

  for (final view in [upright, narrow]) {
    test('no piece hides a name at ${view.width.round()} points', () {
      for (final pieces in [small, four]) {
        final art = _art(pieces, view);
        final snare = art.pieceRect(1);
        // "Charley" is centred under its cymbal, "Grosse caisse" in the drum.
        expect(snare.left - art.centreXOf(0), greaterThan(34));
        expect(art.kickRect.center.dx - snare.right, greaterThan(32));
      }
    });
  }

  test('the kit keeps its height from 900 points on', () {
    expect(DrumKitArt.bandFor(desktop), closeTo(828 * .295, .01));
    expect(DrumKitArt.bandFor(const Size(900, 985)), 250);
    expect(DrumKitArt.bandFor(upright), closeTo(744 * .27, .01));
  });

  test('columns do not overlap on a large kit', () {
    final art = _art(large, desktop);
    expect(art.isLarge, isTrue);
    expect(art.centreXOf(1) - art.centreXOf(0), greaterThan(art.laneWidth));
  });

  test('on the stage, what is further is smaller', () {
    expect(DrumHighwayPainter.scaleAt(0), 1);
    expect(
      DrumHighwayPainter.scaleAt(1000),
      lessThan(DrumHighwayPainter.scaleAt(500)),
    );
    expect(
      DrumHighwayPainter.scaleAt(DrumHighwayPainter.roadMs),
      greaterThan(0),
    );
  });
}
