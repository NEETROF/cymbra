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

import 'player_data.dart';

final _counts = Expando<(List<int>, List<int>)>();

/// How many notes each written measure holds, whatever the hands chosen, or
/// among [notes] when given. Empty for a piece without a table of measures.
///
/// Kept with the notes, so that asking at every frame costs nothing.
List<int> notesPerMeasure(PlayerData data, {List<TimedNote>? notes}) {
  notes ??= data.notes;
  if (data.measureStartMs.isEmpty) return const [];
  final known = _counts[notes];
  if (known != null && identical(known.$1, data.measureStartMs)) {
    return known.$2;
  }
  final counts = List.filled(data.practiceMeasureCount, 0);
  final counted = <int>{};
  var next = 0;
  for (var slot = 0; slot < data.measureStartMs.length; slot++) {
    final end = data.measureEndMs(slot);
    final measure = data.writtenMeasureAt(slot);
    // A repeated measure is written once.
    final count = counted.add(measure) && measure < counts.length;
    while (next < notes.length && notes[next].startMs < end) {
      if (count) counts[measure]++;
      next++;
    }
  }
  final result = List<int>.unmodifiable(counts);
  _counts[notes] = (data.measureStartMs, result);
  return result;
}

final _ranges = Expando<(int, int)>();

/// The lowest and highest notes of the piece, or null when it has none.
(int, int)? pitchesUsed(List<TimedNote> notes) {
  if (notes.isEmpty) return null;
  return _ranges[notes] ??= notes.fold(
    (notes.first.pitch, notes.first.pitch),
    (range, n) => (
      n.pitch < range!.$1 ? n.pitch : range.$1,
      n.pitch > range.$2 ? n.pitch : range.$2,
    ),
  );
}
