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

/// Beam rules shared by the scrolling Staff view and the engraved Partition.
library;

import 'dart:math' as math;
import 'dart:ui';

import '../src/rust/api/musicxml.dart' show BeamState;

/// What [beamGroupsOf] needs to know about a note.
typedef BeamMember = ({
  List<BeamState> beams,
  int staff,
  int voice,
  num onset,
  bool isGrace,
  bool isChord,
});

/// The beam groups of [notes], in reading order. A group belongs to a **voice**,
/// not to a staff: it may start on one staff and end on the other, and two
/// voices may be beamed at once on the same staff.
///
/// [reaches] tells whether a beam can run from one note to a later one; it keeps
/// a group whose end is missing from stretching too far.
List<List<T>> beamGroupsOf<T>(
  Iterable<T> notes, {
  required BeamMember Function(T) member,
  bool Function(T a, T b)? reaches,
}) {
  final groups = <List<T>>[];
  final open = <int, List<List<T>>>{};
  final latest = <int, List<T>>{};
  for (final note in notes) {
    final n = member(note);
    if (n.beams.isEmpty) continue;
    // Some files repeat the beam on every chord member: it joins its
    // principal's group, and never opens or closes one.
    if (n.isChord) {
      final g = latest[n.voice];
      if (g != null && member(g.last).onset == n.onset) g.add(note);
      continue;
    }
    // The primary beam alone opens and closes a group: a secondary beam may end
    // earlier (sixteenth, sixteenth, eighth under one beam).
    final primary = n.beams.first;
    final voiceGroups = open.putIfAbsent(n.voice, () => []);
    bool sameSize(List<T> g) => member(g.last).isGrace == n.isGrace;
    bool onStaff(List<T> g) =>
        sameSize(g) && g.any((m) => member(m).staff == n.staff);
    List<T>? group;
    if (primary == BeamState.begin) {
      // A group still open here lost its end (e.g. on the hidden hand).
      voiceGroups.removeWhere(onStaff);
    } else {
      final joinable = voiceGroups.where(
        (g) => sameSize(g) && (reaches == null || reaches(g.last, note)),
      );
      // Same staff first: some files number the voices of each staff from 1.
      group = joinable.where(onStaff).lastOrNull ?? joinable.lastOrNull;
    }
    if (group == null) {
      group = [];
      groups.add(group);
      voiceGroups.add(group);
    }
    group.add(note);
    latest[n.voice] = group;
    if (primary == BeamState.end) voiceGroups.remove(group);
  }
  return groups;
}

/// Height of a beam running **between** the staves, when the upper heads stem
/// down to it and the lower heads stem up to it. Null when the stems do not
/// face each other, or leave too little room.
double? kneeBeamY(List<Offset> heads, List<bool> ups, double lineGap) {
  var upperEdge = double.negativeInfinity;
  var lowerEdge = double.infinity;
  for (var i = 0; i < heads.length; i++) {
    if (ups[i]) {
      lowerEdge = math.min(lowerEdge, heads[i].dy);
    } else {
      upperEdge = math.max(upperEdge, heads[i].dy);
    }
  }
  if (upperEdge.isInfinite || lowerEdge.isInfinite) return null;
  if (lowerEdge - upperEdge < 3 * lineGap) return null;
  return (upperEdge + lowerEdge) / 2;
}
