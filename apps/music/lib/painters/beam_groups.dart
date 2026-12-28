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

/// Beam rules shared by every view that writes notes.
library;

import 'dart:math' as math;
import 'dart:ui';

import '../src/rust/api/musicxml.dart' show BeamState;
import 'smufl.dart';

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

/// How many beams, or flags, a note takes: from its written type, else from its
/// written length in [quarters].
int beamCountOf(String? noteType, {double? quarters}) => switch (noteType) {
  'eighth' => 1,
  '16th' => 2,
  '32nd' => 3,
  '64th' => 4,
  '128th' => 5,
  null when quarters != null => switch (quarters) {
    > .62 => 0,
    > .32 => 1,
    > .14 => 2,
    > .07 => 3,
    > .035 => 4,
    _ => 5,
  },
  _ => 0,
};

/// From one stacked beam to the next, in staff spaces.
const double beamStep = Smufl.beamThickness + .2;

/// Room the beams, or flags, of a note take past the first one, in staff spaces.
double beamDepth(int count) => count > 1 ? (count - 1) * beamStep : 0;

/// One beam of a group: [level] 0 is the outer one, the others stack towards the
/// heads. It joins the notes [from] and [to] of the group; a [stub] is a short
/// piece at [from], pointing to its neighbour [to].
typedef BeamSpan = ({int level, int from, int to, bool stub});

/// The beams of a group whose notes take [counts] beams each. A level runs over
/// the consecutive notes that have it; a note alone at a level gets a stub, as
/// the sixteenth after a dotted eighth does.
///
/// [struckWithPrevious] tells the notes that share the stem of the one before.
List<BeamSpan> beamSpansOf(
  List<int> counts, {
  bool Function(int index)? struckWithPrevious,
}) {
  final stems = <({int note, int count})>[];
  for (var i = 0; i < counts.length; i++) {
    if (i > 0 && (struckWithPrevious?.call(i) ?? false)) {
      final last = stems.removeLast();
      stems.add((note: last.note, count: math.max(last.count, counts[i])));
    } else {
      stems.add((note: i, count: counts[i]));
    }
  }
  if (stems.length < 2) return const [];
  final spans = <BeamSpan>[
    (level: 0, from: stems.first.note, to: stems.last.note, stub: false),
  ];
  final deepest = stems.map((s) => s.count).reduce(math.max);
  for (var level = 1; level < deepest; level++) {
    for (var start = 0; start < stems.length; start++) {
      if (stems[start].count <= level) continue;
      var end = start;
      while (end + 1 < stems.length && stems[end + 1].count > level) {
        end++;
      }
      final stub = end == start;
      spans.add((
        level: level,
        from: stems[start].note,
        to: stems[stub ? (start == 0 ? 1 : start - 1) : end].note,
        stub: stub,
      ));
      start = end;
    }
  }
  return spans;
}

/// Where [span] starts and ends, given the abscissas of the stems. A stub is one
/// [space] long, less when its neighbour is close.
(double, double) beamEdges(BeamSpan span, List<double> stemXs, double space) {
  final from = stemXs[span.from];
  final to = stemXs[span.to];
  if (!span.stub) return (from, to);
  final length = math.min(space, (to - from).abs() / 2);
  return to > from ? (from, from + length) : (from - length, from);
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
