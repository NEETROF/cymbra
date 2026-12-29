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

import 'performance_scoring_core.dart';
import 'player_data.dart';

/// A small note played just before the one it decorates. The player may play it
/// and never has to: it is not awaited, not judged and never wrong.
class GraceNote {
  const GraceNote(this.note, this.decoratedMs);

  final TimedNote note;

  /// Onset of the note it decorates, or its own end when none follows.
  final int decoratedMs;

  /// Whether it can be played at [t]: a little before its time, and until just
  /// after the note it decorates.
  bool isPlayableAt(double t) =>
      t >= note.startMs - ScoringWindows.freeBindMs &&
      t <= decoratedMs + ScoringWindows.freeBindMs;
}

/// The notes a run asks for, and the small ones it leaves to the player.
typedef AskedNotes = ({List<TimedNote> asked, List<GraceNote> graces});

final _known = Expando<AskedNotes>();

/// Parts [notes], in time order. Kept for each list: this is read at every
/// frame. The list itself is given when it holds no small note.
AskedNotes splitGraceNotes(List<TimedNote> notes) =>
    _known[notes] ??= _split(notes);

AskedNotes _split(List<TimedNote> notes) {
  if (!notes.any((n) => n.isGrace)) return (asked: notes, graces: const []);
  final graces = <GraceNote>[];
  for (final (i, n) in notes.indexed) {
    if (!n.isGrace) continue;
    final decorated = notes
        .skip(i + 1)
        .where((o) => !o.isGrace && o.staff == n.staff)
        .firstOrNull;
    graces.add(GraceNote(n, decorated?.startMs ?? n.startMs + n.durationMs));
  }
  return (
    asked: List.unmodifiable(notes.where((n) => !n.isGrace)),
    graces: List.unmodifiable(graces),
  );
}
