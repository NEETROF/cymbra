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

import '../notation/sign_sounds.dart';
import 'player_data.dart';

/// What bar [measure] sounds like, at the speed the piece is played at: the
/// notes that start in it, each for its whole length. Empty for a silent bar.
List<SignSound> measureSounds(PlayerData data, int measure) {
  final starts = data.measureStartMs;
  if (measure < 0 || measure >= starts.length) return const [];
  final from = starts[measure];
  final to = measure + 1 < starts.length
      ? starts[measure + 1]
      : data.songEndMs.round();
  int scaled(int ms) => (ms / data.speed).round();
  return [
    for (final note in data.notes)
      if (note.startMs >= from && note.startMs < to)
        (
          atMs: scaled(note.startMs - from),
          ms: scaled(note.durationMs),
          pitch: note.pitch,
          velocity: kMeasureVelocity,
          accent: false,
        ),
  ]..sort((a, b) => a.atMs.compareTo(b.atMs));
}

const int kMeasureVelocity = 84;

/// The bar played at [timeMs], the nearest one before the piece or after it.
/// Null when nothing is heard in it.
int? soundingMeasureAt(PlayerData data, double timeMs) {
  final starts = data.measureStartMs;
  if (starts.isEmpty) return null;
  final found = starts.lastIndexWhere((start) => start <= timeMs);
  return soundingMeasure(data, found < 0 ? 0 : found);
}

/// [measure], or null when nothing is heard in it.
int? soundingMeasure(PlayerData data, int measure) =>
    measureSounds(data, measure).isEmpty ? null : measure;

/// The first time the written bar [written] is played, when it is heard.
int? soundingWrittenMeasure(PlayerData data, int written) {
  final played = data.writtenMeasureOf;
  return soundingMeasure(
    data,
    played.isEmpty ? written : played.indexOf(written),
  );
}
