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

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:music/state/notation_playback.dart';
import 'package:music/state/player_data.dart';
import 'package:music/state/tempo_timeline.dart';

import '../support/notation_fakes.dart';
import '../support/tempo_fixtures.dart';

void main() {
  group('shared fixtures (same times as the engine)', () {
    final names = [
      for (final f in Directory(tempoFixtures).listSync())
        if (f.path.endsWith('.expected.json'))
          f.uri.pathSegments.last.replaceAll('.expected.json', ''),
    ]..sort();

    test('are found', () => expect(names, hasLength(greaterThanOrEqualTo(7))));

    for (final name in names) {
      test(name, () {
        final want = tempoFixtureExpected(name);
        final got = notationToTimedNotes(tempoFixtureDocument(name));
        expect(got.bpm, want['mainTempo'] ?? kDefaultBpm);
        expect(got.measureStartMs, want['measureStartMs']);
        expect(got.songEndMs.round(), want['songEndMs']);
        expect([
          for (final n in got.notes) [n.pitch, n.startMs, n.durationMs],
        ], want['notes']);
        final beats = want['beatsMs'] as List;
        expect(got.tempo.beatsMs, hasLength(beats.length));
        for (final (i, bar) in beats.indexed) {
          expect(got.tempo.beatsMs[i], [
            for (final t in bar as List) closeTo(t as num, 1e-3),
          ], reason: 'bar $i');
        }
      });
    }
  });

  // 120 for two quarters, then 60: the bar lasts 3 s, not 2 or 4.
  final change = tempoFixturePlayer('change-inside-bar');

  test('the tempo read at the playhead is the one being played', () {
    expect(change.copyWith(elapsedMs: 0).currentBpm, 120);
    expect(change.copyWith(elapsedMs: 999).currentBpm, 120);
    expect(change.copyWith(elapsedMs: 1000).currentBpm, 60);
    expect(change.copyWith(elapsedMs: 5000).currentBpm, 60);
    // It is announced from the first note, during the lead-in too.
    expect(change.copyWith(elapsedMs: -500).currentBpm, 120);
    expect(change.bpmDigits, 3);
  });

  test('a repeat brings the tempo of its written bar back', () {
    final repeat = tempoFixturePlayer('repeat-held-note-ritardando');
    expect(repeat.copyWith(elapsedMs: 4500).currentBpm, 60);
    expect(repeat.copyWith(elapsedMs: 5000).currentBpm, 120);
  });

  test('without a score the one known tempo is announced', () {
    const demo = PlayerData(bpm: 80);
    expect(demo.currentBpm, 80);
    expect(demo.bpmDigits, 2);
  });

  test('the place in a bar is the written one, not the time elapsed', () {
    // One second in: two of the four quarters are played, a third of the time.
    expect(change.measureAt(1000)?.fraction, closeTo(0.5, 1e-9));
    expect(change.measureAt(2000)?.fraction, closeTo(0.75, 1e-9));
    expect(change.measureAt(3000), (index: 1, fraction: 0.0));
  });

  test('a note keeps its written length whatever the tempo', () {
    // Quarters before and after the change: 500 ms, then 1000 ms.
    final bar = change.notes.take(4);
    expect(bar.map((n) => n.durationMs), [500, 500, 1000, 1000]);
    expect(bar.map((n) => n.quarters), everyElement(1.0));
  });

  test('a practice range replays the bars at their own tempo', () {
    // Unrolled off, as a practice run plays them: 1 (fast), 2 (slowing), 3.
    final d = notationToTimedNotes(
      tempoFixtureDocument('repeat-held-note-ritardando'),
      unroll: false,
    );
    expect(d.measureStartMs, [0, 2000, 5000]);
    expect(d.tempo.bpmAt(d.measureStartMs[1].toDouble()), 120);
    expect(d.tempo.bpmAt(d.measureStartMs[2].toDouble()), 60);
    expect(d.tempo.beatsMs[1], [2000, 2500, 3000, 4000]);
  });

  test('a run started on a rounded bar line hears its downbeat', () {
    // At 97 to the quarter no bar line falls on a whole millisecond.
    final d = notationToTimedNotes(
      sampleManyMeasureDocument(bars: 12, bpm: 97),
    );
    for (final start in d.measureStartMs) {
      final crossed = metronomeBeatsCrossed(
        beatsMs: d.tempo.beatsMs,
        beats: 4,
        bpm: d.bpm,
        from: start.toDouble(),
        to: start + 1,
      );
      expect(crossed.single.accent, isTrue, reason: 'bar at $start');
    }
  });
}
