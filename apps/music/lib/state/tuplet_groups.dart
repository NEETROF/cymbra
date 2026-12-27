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

import '../src/rust/api/musicxml.dart';

/// The notes and rests that share one tuplet number.
class TupletGroup {
  TupletGroup._(this.actual, this.from) : _end = from;

  /// The number written: 3 for a triplet.
  final int actual;

  /// Where the tuplet starts in its measure, on a note or on a rest.
  final int from;

  final List<NoteEvent> members = [];

  int _end;
  double _unit = double.infinity;

  void _add(NoteEvent n) {
    members.add(n);
    // Notes struck together count once.
    if (n.positionDivisions < _end) return;
    _end = n.positionDivisions + n.durationDivisions;
    final plain = n.durationDivisions / (2 - 1 / (1 << n.dots));
    if (plain < _unit) _unit = plain;
  }

  /// Whether the durations fill the tuplet: as many of its shortest value as
  /// its number, or several times that. The file's rounding is allowed for.
  bool get _complete {
    final span = _unit * actual;
    final times = (_end - from) / span;
    return times > .9 && (times - times.round()).abs() < .05;
  }
}

/// The tuplets of a measure, from how long its notes and rests last: neither a
/// rest, nor mixed values, nor notes struck together move a number.
List<TupletGroup> tupletGroupsOf(List<NoteEvent> notes) {
  final voices = <int, List<NoteEvent>>{};
  for (final n in notes) {
    if (!n.isGrace) voices.putIfAbsent(n.voice, () => []).add(n);
  }
  return [
    for (final voice in voices.values)
      if (_playsBothStavesAtOnce(voice))
        for (final staff in {for (final n in voice) n.staff})
          ..._groupsOf([
            for (final n in voice)
              if (n.staff == staff) n,
          ])
      else
        // A voice may cross from one staff to the other within a tuplet.
        ..._groupsOf(voice),
  ];
}

/// Some files give the same voice to both staves.
bool _playsBothStavesAtOnce(List<NoteEvent> voice) {
  final ends = <int, int>{};
  final sorted = _byPosition(voice);
  for (final n in sorted) {
    for (final MapEntry(key: staff, value: end) in ends.entries) {
      if (staff != n.staff && n.positionDivisions < end) return true;
    }
    ends[n.staff] = n.positionDivisions + n.durationDivisions;
  }
  return false;
}

List<NoteEvent> _byPosition(List<NoteEvent> notes) =>
    [...notes]
      ..sort((a, b) => a.positionDivisions.compareTo(b.positionDivisions));

List<TupletGroup> _groupsOf(List<NoteEvent> voice) {
  final groups = <TupletGroup>[];
  TupletGroup? open;
  void close() {
    final group = open;
    if (group != null && !group.members.every((n) => n.isRest)) {
      groups.add(group);
    }
    open = null;
  }

  for (final n in _byPosition(voice)) {
    final actual = n.tuplet?.actual ?? 0;
    if (open case final group?) {
      final next = n.positionDivisions >= group._end;
      if (next &&
          (actual != group.actual ||
              n.positionDivisions > group._end ||
              group._complete)) {
        close();
      }
    }
    if (actual < 2) continue;
    (open ??= TupletGroup._(actual, n.positionDivisions))._add(n);
  }
  close();
  return groups;
}
