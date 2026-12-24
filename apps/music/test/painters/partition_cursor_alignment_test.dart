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

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/painters/partition_painter.dart';
import 'package:music/src/rust/api/musicxml.dart';
import 'package:music/state/notation_playback.dart';
import 'package:music/state/tempo_timeline.dart';

import '../support/notation_fakes.dart';
import '../support/test_fonts.dart';

const _w = 900;
const _h = 400;

/// One 4/4 measure of four quarters on the beat (divisions 4 → 16 per measure).
ScoreDocument _fourQuarters([
  TimeSignature lastTime = const TimeSignature(beats: 4, beatType: 4),
  List<TempoChange> tempoMap = const [],
  List<Clef> clefs = const [],
]) => ScoreDocument(
  tempoMap: tempoMap,
  instruments: const [],
  playOrder: const [],
  meta: const ScoreMeta(title: 'P', composer: 'C'),
  staves: 1,
  attributes: Attributes(
    divisions: 4,
    clefs: const [
      Clef(staff: 1, sign: ClefSign.g, line: 2, positionDivisions: 0),
    ],
    keyFifths: 0,
    time: lastTime,
  ),
  measures: [
    NotationMeasure(
      repeats: noRepeats,
      index: 0,
      clefs: clefs,
      keyFifths: 0,
      time: const TimeSignature(beats: 4, beatType: 4),
      minWidth: 200,
      columns: const [],
      directions: const [],
      notes: [
        for (var i = 0; i < 4; i++)
          noteEvent(
            positionDivisions: i * 4,
            pitch: const Pitch(step: 'B', octave: 4, alter: 0),
          ),
      ],
    ),
  ],
);

/// Renders the measure at [elapsedMs] and returns the playhead's x (the teal
/// stroke's ink centre) together with every note head's ink centre on the B4
/// row, both in painter pixels.
Future<({double cursorX, List<double> headXs})> _probe(
  double elapsedMs, {
  ScoreDocument? document,
}) async {
  final score = document ?? _fourQuarters();
  final played = notationToTimedNotes(score);
  final painter = PartitionPainter(
    document: score,
    systems: [
      System(measures: Uint32List.fromList([0]), staves: 1),
    ],
    elapsedMs: elapsedMs,
    measureStartMs: const [0],
    songEndMs: score.tempoMap.isEmpty ? 4000 : played.songEndMs,
    tempo: score.tempoMap.isEmpty ? TempoTimeline.none : played.tempo,
  );
  final rec = ui.PictureRecorder();
  painter.paint(Canvas(rec), const Size(_w * 1.0, _h * 1.0));
  final img = await rec.endRecording().toImage(_w, _h);
  final b = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!;

  // The playhead is the only teal (CymbraColors.secondary, 0xFF44E2CD) ink.
  var sum = 0.0, n = 0;
  for (var x = 0; x < _w; x++) {
    for (var y = 60; y < 220; y++) {
      final i = (y * _w + x) * 4;
      if (b.getUint8(i) < 120 &&
          b.getUint8(i + 1) > 190 &&
          b.getUint8(i + 2) > 170 &&
          b.getUint8(i + 3) > 200) {
        sum += x;
        n++;
      }
    }
  }

  // Note heads: the widest opaque row is the B4 line; each run of ink on it
  // that is at least half a head wide is a head, taken at its mid-point.
  var maxRow = 0, headY = 0;
  for (var y = 60; y < 220; y++) {
    var row = 0;
    for (var x = 0; x < _w; x++) {
      if (b.getUint8((y * _w + x) * 4 + 3) > 200) row++;
    }
    if (row > maxRow) {
      maxRow = row;
      headY = y;
    }
  }
  final heads = <double>[];
  var runStart = -1;
  for (var x = 0; x < _w; x++) {
    final on = b.getUint8((headY * _w + x) * 4 + 3) > 200;
    if (on && runStart < 0) runStart = x;
    if (!on && runStart >= 0) {
      if (x - runStart >= 8) heads.add((runStart + x - 1) / 2);
      runStart = -1;
    }
  }
  img.dispose();
  return (cursorX: n > 0 ? sum / n : -1.0, headXs: heads);
}

void main() {
  setUpAll(loadBravura);

  // The playhead used to be placed by the raw measure fraction
  // (measureX + fraction * measureWidth) while the heads were placed on note
  // columns inset from the bar line — so it sat ~13 px *behind* the downbeat,
  // caught up mid-measure and overshot by ~9 px on the last beat. It now rides
  // the same column mapping, so it lands on the head it points at.
  test('the playhead sits on the note it points at, every beat', () async {
    for (var beat = 0; beat < 4; beat++) {
      final r = await _probe(beat * 1000.0);
      // The head columns are the last four runs (the clef makes the first ones).
      final heads = r.headXs.sublist(r.headXs.length - 4);
      final target = heads[beat];
      expect(
        (r.cursorX - target).abs(),
        lessThan(3),
        reason:
            'beat $beat: playhead at ${r.cursorX}, head at $target '
            '(heads: ${r.headXs})',
      );
    }
  });

  test('a later metre does not move the notes of an earlier bar', () async {
    // The piece ends in 3/8: sizing this 4/4 bar with it piled the last beats
    // up at the closing bar line.
    final changed = _fourQuarters(const TimeSignature(beats: 3, beatType: 8));
    final plain = await _probe(2000);
    final probed = await _probe(2000, document: changed);
    expect(probed.headXs, plain.headXs);
    expect(probed.cursorX, plain.cursorX);
  });

  test('the playhead stays on the notes when the tempo changes', () async {
    // 120 for two quarters, then 60: beats at 0, 500, 1000 and 2000 ms.
    final score = _fourQuarters(const TimeSignature(beats: 4, beatType: 4), [
      ...steadyTempo(120),
      const TempoChange(measureIndex: 0, positionDivisions: 8, quarterBpm: 60),
    ]);
    for (final (beat, ms) in const [0.0, 500.0, 1000.0, 2000.0].indexed) {
      final r = await _probe(ms, document: score);
      final target = r.headXs[r.headXs.length - 4 + beat];
      expect((r.cursorX - target).abs(), lessThan(3), reason: 'beat $beat');
    }
  });

  test('the playhead crosses a clef written inside the bar steadily', () async {
    final score = _fourQuarters(
      const TimeSignature(beats: 4, beatType: 4),
      const [],
      const [Clef(staff: 1, sign: ClefSign.c, line: 3, positionDivisions: 8)],
    );
    // The clef sits between beats 2 and 3. The playhead still lands on both
    // heads, and is half-way between them at the middle of the beat.
    final from = (await _probe(1000, document: score)).cursorX;
    final middle = (await _probe(1500, document: score)).cursorX;
    final to = (await _probe(2000, document: score)).cursorX;
    // On a wide line the clef moves no head; without it their ink stands alone.
    final heads = (await _probe(0, document: _fourQuarters())).headXs;
    expect(heads, contains(closeTo(from, 1.5)));
    expect(heads, contains(closeTo(to, 1.5)));
    expect(middle, closeTo((from + to) / 2, 1.5));
  });
}
