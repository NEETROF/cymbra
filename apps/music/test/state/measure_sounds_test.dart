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
import 'package:music/state/measure_sounds.dart';
import 'package:music/state/player_data.dart';

TimedNote _note(int pitch, int startMs, int durationMs) =>
    TimedNote(pitch: pitch, startMs: startMs, durationMs: durationMs);

void main() {
  // Three bars of one second: the second one is silent.
  final piece = PlayerData(
    notes: [_note(64, 500, 500), _note(60, 0, 1500), _note(67, 2000, 1000)],
    measureStartMs: const [0, 1000, 2000],
    songEndMs: 3000,
  );

  test('a bar has the notes that start in it, in order of time', () {
    final sounds = measureSounds(piece, 0);
    expect(sounds.map((s) => (s.pitch, s.atMs, s.ms)), [
      (60, 0, 1500),
      (64, 500, 500),
    ]);
    // The last bar ends with the piece.
    expect(measureSounds(piece, 2).single.atMs, 0);
  });

  test('it is heard at the speed the piece is played at', () {
    final sounds = measureSounds(piece.copyWith(speed: .5), 0);
    expect(sounds.last.atMs, 1000);
    expect(sounds.last.ms, 1000);
  });

  test('no bar for a place without music', () {
    expect(measureSounds(piece, -1), isEmpty);
    expect(measureSounds(piece, 3), isEmpty);
    expect(soundingMeasure(piece, 1), isNull);
    expect(soundingMeasureAt(const PlayerData(), 0), isNull);
  });

  test('the bar at a moment, the nearest one outside of the piece', () {
    expect(soundingMeasureAt(piece, -800), 0);
    expect(soundingMeasureAt(piece, 999), 0);
    expect(soundingMeasureAt(piece, 1200), isNull);
    expect(soundingMeasureAt(piece, 9000), 2);
  });

  test('a written bar is the first one played for it', () {
    final repeated = piece.copyWith(writtenMeasureOf: const [0, 0, 1]);
    expect(soundingWrittenMeasure(repeated, 0), 0);
    expect(soundingWrittenMeasure(repeated, 1), 2);
    expect(soundingWrittenMeasure(repeated, 7), isNull);
    expect(soundingWrittenMeasure(piece, 2), 2);
  });
}
