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
import 'package:music/theme/play_palette.dart';
import 'package:music/painters/drum_cascade_painter.dart';
import 'package:music/painters/drum_highway_painter.dart';
import 'package:music/painters/drum_kit_art.dart';
import 'package:music/painters/drum_surface_painter.dart';
import 'package:music/painters/staff_painter.dart';
import 'package:music/state/player_data.dart';

import '../support/tempo_fixtures.dart';
import '../support/test_fonts.dart';

/// Records the horizontal lines drawn, the grids' rules. A fake, not a mock:
/// everything else the painters draw must go through untouched.
class _RuleCanvas extends Fake implements Canvas {
  final List<double> ys = [];

  @override
  void drawLine(Offset p1, Offset p2, Paint paint) {
    if (p1.dy == p2.dy && paint.maskFilter == null) ys.add(p1.dy);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

const _size = Size(400, 300);

List<double> _rules(CustomPainter painter) {
  final canvas = _RuleCanvas();
  painter.paint(canvas, _size);
  return canvas.ys;
}

Future<List<int>> _staff(TimedNote note, {required int bpm}) async {
  final recorder = ui.PictureRecorder();
  StaffPainter(
    notes: [note],
    elapsedMs: 0,
    activeNotes: const {},
    bpm: bpm,
    songEndMs: 8000,
    measureStartMs: const [0, 4000],
  ).paint(Canvas(recorder), _size);
  final image = await recorder.endRecording().toImage(400, 300);
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  return data!.buffer.asUint8List();
}

void main() {
  setUpAll(loadBravura);

  group('the drum grids rule the beats where they sound', () {
    // 120 for two quarters, then 60: beats at 0, 500, 1000, 2000…
    final piece = tempoFixturePlayer('change-inside-bar');
    DrumSurfaceData data(List<int> bars, List<List<double>> beats) =>
        DrumSurfaceData(
          lanes: const [],
          notes: const [],
          elapsedMs: 0,
          measureStartMs: bars,
          beatsMs: beats,
          kit: const DrumKitPaint(
            palette: PlayPalette.former,
            struck: {},
            nowMs: 0,
          ),
        );
    final grids =
        <String, CustomPainter Function(List<int>, List<List<double>>)>{
          'highway': (bars, beats) => DrumHighwayPainter(data(bars, beats)),
          'cascade': (bars, beats) => DrumCascadePainter(data(bars, beats)),
        };
    for (final MapEntry(key: name, value: grid) in grids.entries) {
      test(name, () {
        // A bar line at each expected instant says where a rule belongs.
        final expected = _rules(
          grid(const [0, 500, 1000, 2000, 3000, 4000], const []),
        );
        final drawn = _rules(grid(piece.measureStartMs, piece.tempo.beatsMs));
        expect(expected.toSet(), hasLength(greaterThanOrEqualTo(4)));
        expect(drawn.toSet(), expected.toSet());
      });
    }
  });

  test('a figure is drawn from its written length, not its duration', () async {
    // No notated type, so the head is inferred: one second is a half note at
    // 120 but a quarter at 60, and the staff knows only the main tempo.
    TimedNote note(double quarters) => TimedNote(
      pitch: 72,
      startMs: 500,
      durationMs: 1000,
      diatonic: 35,
      quarters: quarters,
    );
    final quarter = await _staff(note(1), bpm: 120);
    expect(quarter, await _staff(note(1), bpm: 60));
    expect(quarter, isNot(await _staff(note(2), bpm: 120)));
  });
}
