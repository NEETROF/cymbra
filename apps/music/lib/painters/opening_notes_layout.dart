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

/// Where each sign of an opening goes on its paper. Pure, so the choices (what
/// fits, which notes share a beam) are tested without a canvas.
library;

import 'dart:math' as math;
import 'dart:ui';

import '../notation/opening_notes.dart';
import 'partition_spacing.dart' show restExtent;
import 'smufl.dart';

/// Rounding margin when adding durations of tuplets.
const _tick = 1e-6;

/// An event with its place. Heights are counted in staff spaces, downwards from
/// the top line.
class PlacedEvent {
  PlacedEvent({
    required this.event,
    required this.x,
    required this.onset,
    required this.leftUpTo,
    required this.highest,
    required this.lowest,
  });

  final OpeningEvent event;

  /// Centre of the heads or of the rest.
  final double x;

  /// From the start of a full bar, in quarter notes.
  final double onset;

  /// Highest degree played by the left hand, or by a foot on a drum staff.
  final int leftUpTo;
  final double highest;
  final double lowest;
}

/// Notes under one beam, or a single note with its stem.
class PlacedGroup {
  PlacedGroup(this.events, {required this.up, required this.stemEnd});

  final List<PlacedEvent> events;
  final bool up;

  /// Height the stems reach.
  final double stemEnd;
}

class PlacedTuplet {
  PlacedTuplet({
    required this.number,
    required this.from,
    required this.to,
    required this.y,
    required this.above,
    required this.beamed,
  });

  final int number;
  final double from;
  final double to;
  final double y;
  final bool above;

  /// Under one beam of its own, so it needs no bracket.
  final bool beamed;
}

class PlacedVoice {
  PlacedVoice({
    required this.events,
    required this.groups,
    required this.tuplets,
  });

  final List<PlacedEvent> events;
  final List<PlacedGroup> groups;
  final List<PlacedTuplet> tuplets;
}

class OpeningLayout {
  OpeningLayout._({
    required this.space,
    required this.top,
    required this.left,
    required this.right,
    required this.keyX,
    required this.timeX,
    required this.barlines,
    required this.voices,
    required this.topLineDegree,
  });

  final double space;

  /// Height of the top line.
  final double top;
  final double left;
  final double right;
  final double keyX;
  final double timeX;
  final List<double> barlines;
  final List<PlacedVoice> voices;
  final int topLineDegree;

  double positionOf(OpeningNote note) => (topLineDegree - note.degree) / 2;
}

/// Number of beams or flags of a written value.
int beamCount(int value) =>
    value < 8 ? 0 : (math.log(value / 4) / math.ln2).round();

/// Height of the "open" mark over a hit: clear of its stem.
double openMarkY(PlacedVoice voice, PlacedEvent placed) {
  final group = voice.groups
      .where((g) => g.up && g.events.contains(placed))
      .firstOrNull;
  return (group?.stemEnd ?? placed.highest) - .9;
}

extension OpeningStaffGeometry on OpeningNotes {
  /// Degree written on the bottom line: E4 in the treble clef.
  int get bottomLineDegree => switch (clef) {
    OpeningClef.percussion => 30,
    OpeningClef.treble => 32 - 2 * (clefLine - 1),
    OpeningClef.bass => 24 - 2 * (clefLine - 1),
    OpeningClef.alto => 28 - 2 * (clefLine - 1),
  };

  /// Steps the key signature moves up from its place in the treble clef.
  int get keyShift {
    final up = (30 - bottomLineDegree) % 7;
    return up > 3 ? up - 7 : up;
  }
}

/// Places [opening] on a paper of [size], with staff spaces of [space] at most.
///
/// Whole bars are kept while the notes stay legible; a first bar too long for the
/// paper is cut at a beat. What is left out is never squeezed in.
///
/// With [atMost], a melody shows at most that many, well apart: a rest, a note, the
/// notes under one beam and a bar line count for one each. A drum bar stays whole.
OpeningLayout layOutOpening(
  OpeningNotes opening,
  Size size,
  double space, {
  int? atMost,
}) {
  var s = opening.isDrums ? space * .81 : space;
  var layout = _layOut(opening, size, s, atMost);
  final (above, below) = _extent(layout);
  // One space of margin above and below the signs.
  final height = below - above + 2;
  if (height * s > size.height) {
    s = size.height / height;
    layout = _layOut(opening, size, s, atMost);
  }
  final (high, low) = _extent(layout);
  final highestTop = (1 - high) * s;
  final top = math.max(
    highestTop,
    math.min(layout.top, size.height - (low + 1) * s),
  );
  return OpeningLayout._(
    space: s,
    top: top,
    left: layout.left,
    right: layout.right,
    keyX: layout.keyX,
    timeX: layout.timeX,
    barlines: layout.barlines,
    voices: layout.voices,
    topLineDegree: layout.topLineDegree,
  );
}

/// Highest and lowest sign, in staff spaces from the top line.
(double, double) _extent(OpeningLayout layout) {
  var high = -1.0;
  var low = 5.0;
  for (final voice in layout.voices) {
    for (final e in voice.events) {
      if (e.event.isRest) {
        // The shortest rests hang below the staff.
        if (e.event.value >= 32) {
          final ink = restExtent(Smufl.shortRest(beamCount(e.event.value)));
          high = math.min(high, 2 - ink.top);
          low = math.max(low, 2 + ink.bottom);
        }
        continue;
      }
      high = math.min(high, e.highest - .5);
      low = math.max(low, e.lowest + .5);
      if (e.event.notes.any((n) => n.head == OpeningHead.openCross)) {
        high = math.min(high, openMarkY(voice, e) - .4);
      }
    }
    for (final g in voice.groups) {
      high = math.min(high, g.stemEnd);
      low = math.max(low, g.stemEnd);
    }
    for (final t in voice.tuplets) {
      high = math.min(high, t.y - .6);
      low = math.max(low, t.y + .6);
    }
  }
  return (high, low);
}

OpeningLayout _layOut(OpeningNotes opening, Size size, double s, int? atMost) {
  final drums = opening.isDrums;
  final pad = drums ? math.min(12.0, s * 1.8) : s * 1.3;
  final right = size.width - pad;
  final keyX = pad + s * 3.4;
  final signs = opening.keyFifths.abs();
  var x = keyX + signs * s * .95 + s * (signs > 0 ? .6 : .1);
  // Without notes, the metre stands away from the clef.
  if (drums) x = pad + s * (opening.hasNotes ? 2 : 3.2);
  // A metre such as 12/8 is centred on its wider figure.
  final wide = opening.beats > 9 || opening.beatType > 9;
  if (wide) x += s * .8;
  final timeX = x;
  if (opening.beatType > 0) x += s * (wide ? 3.7 : 2.9);

  final placed = opening.hasNotes
      ? (drums
            ? _drums(opening, x, right, s)
            : _melody(opening, x, right, s, atMost))
      : (voices: <PlacedVoice>[], barlines: <double>[]);
  return OpeningLayout._(
    space: s,
    top: size.height / 2 - s * (drums ? 1.4 : 2.3),
    left: pad,
    right: right,
    keyX: keyX,
    timeX: timeX,
    barlines: placed.barlines,
    voices: placed.voices,
    topLineDegree: opening.bottomLineDegree + 8,
  );
}

typedef _Placed = ({List<PlacedVoice> voices, List<double> barlines});

/// Widths of cells sharing [available]: in proportion to their weight, but never
/// under their minimum. `null` when the minimums alone do not fit.
List<double>? shareWidth(
  List<({double weight, double min})> cells,
  double available,
) {
  final least = cells.fold(0.0, (sum, c) => sum + c.min);
  if (least > available) return null;
  final fixed = <int>{};
  while (true) {
    var room = available;
    var weight = 0.0;
    for (final (i, c) in cells.indexed) {
      fixed.contains(i) ? room -= c.min : weight += c.weight;
    }
    final unit = weight == 0 ? 0.0 : room / weight;
    final short = [
      for (final (i, c) in cells.indexed)
        if (!fixed.contains(i) && c.weight * unit < c.min) i,
    ];
    if (short.isEmpty) {
      return [
        for (final (i, c) in cells.indexed)
          fixed.contains(i) ? c.min : c.weight * unit,
      ];
    }
    fixed.addAll(short);
  }
}

// ---------------------------------------------------------------- one melody

_Placed _melody(
  OpeningNotes opening,
  double from,
  double to,
  double s,
  int? atMost,
) {
  final bars = opening.voices.single;
  if (atMost != null) {
    final placed = _firstSigns(opening, from, to, s, atMost);
    if (placed != null) return placed;
  }
  for (var kept = bars.length; kept > 0; kept--) {
    final placed = _placeBars(
      opening,
      bars.take(kept).toList(),
      from,
      to,
      s,
      closed: kept < bars.length,
    );
    if (placed != null) return placed;
  }
  // The first bar alone is too long: cut it at a beat, then at a note.
  final first = bars.first;
  final onsets = _onsets(opening, first, isFirst: true);
  for (final onBeat in [true, false]) {
    for (var kept = first.length - 1; kept > 0; kept--) {
      if (onBeat && !_isBeat(opening, onsets[kept])) continue;
      final cut = [first.take(kept).toList()];
      if (cut.single.every((e) => e.isRest)) continue;
      // The onsets come from the whole bar, so the beams stay on the beat.
      final placed = _placeBars(
        opening,
        cut,
        from,
        to,
        s,
        closed: false,
        firstOnset: onsets.first,
      );
      if (placed != null) return placed;
    }
  }
  return (voices: const [], barlines: const []);
}

/// The first [atMost] of a melody, fewer when they would not stand well apart; `null`
/// when not even one note does.
_Placed? _firstSigns(
  OpeningNotes opening,
  double from,
  double to,
  double s,
  int atMost,
) {
  final bars = opening.voices.single;
  // Where the melody may stop: that many notes of that bar, closed or not.
  final stops = <({int bar, int notes, bool closed})>[];
  for (final (b, bar) in bars.indexed) {
    if (stops.length >= atMost) break;
    final onsets = _onsets(opening, bar, isFirst: b == 0);
    final groups = beamGroups(opening, bar, onsets);
    final beamed = {for (final g in groups) ...g.take(g.length - 1)};
    for (var i = 0; i < bar.length; i++) {
      // Never inside a beam.
      if (!beamed.contains(i)) {
        stops.add((bar: b, notes: i + 1, closed: false));
      }
    }
    if (b + 1 < bars.length) {
      stops.add((bar: b, notes: bar.length, closed: true));
    }
  }
  final first = bars.first;
  final onset = _onsets(opening, first, isFirst: true).first;
  for (final stop in [
    ...stops.take(atMost).toList().reversed,
    // A first beam too long for the paper is cut at a note.
    for (var n = first.length; n > 0; n--) (bar: 0, notes: n, closed: false),
  ]) {
    final kept = [
      ...bars.take(stop.bar),
      bars[stop.bar].take(stop.notes).toList(),
    ];
    if (kept.every((bar) => bar.every((e) => e.isRest))) continue;
    final placed = _placeBars(
      opening,
      kept,
      from,
      to,
      s,
      closed: stop.closed,
      firstOnset: onset,
      apart: 2.2,
    );
    if (placed != null) return placed;
  }
  return null;
}

bool _isBeat(OpeningNotes opening, double onset) {
  final beats = onset / opening.beatQuarters;
  return (beats - beats.round()).abs() < _tick;
}

/// Onsets in a full bar. The first bar may have lost its silence, or be a pick-up:
/// it then ends with the bar.
List<double> _onsets(
  OpeningNotes opening,
  List<OpeningEvent> bar, {
  required bool isFirst,
  double? first,
}) {
  final length = bar.fold(0.0, (sum, e) => sum + e.quarters);
  var at =
      first ?? (isFirst ? math.max(0.0, opening.barQuarters - length) : 0.0);
  return [
    for (final event in bar)
      () {
        final onset = at;
        at += event.quarters;
        return onset;
      }(),
  ];
}

_Placed? _placeBars(
  OpeningNotes opening,
  List<List<OpeningEvent>> bars,
  double from,
  double to,
  double s, {
  required bool closed,
  double? firstOnset,

  /// Least width of a note, in staff spaces.
  double apart = 1.3,
}) {
  final onsetsOf = [
    for (final (b, bar) in bars.indexed)
      _onsets(opening, bar, isFirst: b == 0, first: b == 0 ? firstOnset : null),
  ];
  final groupsOf = [
    for (final (b, bar) in bars.indexed) beamGroups(opening, bar, onsetsOf[b]),
  ];
  final (:cells, :cellOf, :barCells) = _cellsOf(
    bars,
    groupsOf,
    s,
    closed: closed,
    apart: apart,
  );
  final widths = shareWidth(cells, to - from);
  if (widths == null) return null;
  final starts = <double>[];
  var x = from;
  for (final w in widths) {
    starts.add(x);
    x += w;
  }

  final events = <PlacedEvent>[];
  final groups = <PlacedGroup>[];
  final tuplets = <PlacedTuplet>[];
  for (final (b, bar) in bars.indexed) {
    final placed = [
      for (final (i, event) in bar.indexed)
        _place(
          opening,
          event,
          x: () {
            final cell = cellOf[(b, i)]!;
            if (event.fillsBar) return starts[cell] + widths[cell] / 2;
            final unit = widths[cell] / cells[cell].weight;
            return starts[cell] +
                math.min(math.max(unit * .36, s * .66), widths[cell] * .6);
          }(),
          onset: onsetsOf[b][i],
          // A piece that opens in the bass clef opens with the left hand.
          leftUpTo: opening.clef == OpeningClef.bass ? _allLeft : _noneLeft,
        ),
    ];
    events.addAll(placed);
    final barGroups = <PlacedGroup>[
      for (final indexes in groupsOf[b])
        ?_stemmed([for (final i in indexes) placed[i]]),
    ];
    groups.addAll(barGroups);
    tuplets.addAll(_tuplets(placed, barGroups));
  }
  return (
    voices: [PlacedVoice(events: events, groups: groups, tuplets: tuplets)],
    barlines: [
      for (final cell in barCells)
        starts[cell] + math.min(widths[cell] * .3, s),
    ],
  );
}

/// The width asked by each note, sign and bar line, in order, and which cell
/// belongs to which.
({
  List<({double weight, double min})> cells,
  Map<(int, int), int> cellOf,
  List<int> barCells,
})
_cellsOf(
  List<List<OpeningEvent>> bars,
  List<List<List<int>>> groupsOf,
  double s, {
  required bool closed,
  required double apart,
}) {
  final cells = <({double weight, double min})>[];
  final cellOf = <(int, int), int>{};
  final barCells = <int>[];
  for (final (b, bar) in bars.indexed) {
    if (b > 0) {
      barCells.add(cells.length);
      cells.add((weight: .5, min: s * .8));
    }
    // Notes that share a beam stand closer, the last one a little less.
    final beamed = {
      for (final g in groupsOf[b])
        if (g.length > 1)
          for (final i in g) i: i == g.last ? .86 : .74,
    };
    for (final (i, event) in bar.indexed) {
      if (event.notes.any((n) => n.accidental.isNotEmpty)) {
        cells.add((weight: .2, min: s * .9));
      }
      cellOf[(b, i)] = cells.length;
      cells.add((
        weight: beamed[i] ?? _weight(event),
        min: s * (apart + event.dots * .5),
      ));
    }
  }
  if (closed) {
    barCells.add(cells.length);
    cells.add((weight: .3, min: s * .8));
  }
  return (cells: cells, cellOf: cellOf, barCells: barCells);
}

double _weight(OpeningEvent event) => switch (event.value) {
  <= 1 => 2.2,
  2 => event.isRest ? 1.2 : 1.7,
  >= 8 when event.isRest => .7,
  _ => 1,
};

PlacedEvent _place(
  OpeningNotes opening,
  OpeningEvent event, {
  required double x,
  required double onset,
  required int leftUpTo,
}) {
  final top = opening.bottomLineDegree + 8;
  return PlacedEvent(
    event: event,
    x: x,
    onset: onset,
    leftUpTo: leftUpTo,
    highest: event.isRest ? 2 : (top - event.notes.last.degree) / 2,
    lowest: event.isRest ? 2 : (top - event.notes.first.degree) / 2,
  );
}

/// The notes that share a beam, as indexes in [bar]; a note that takes no beam is
/// alone, and rests are left out.
///
/// A beam stays inside a beat. Plain eighths alone run over a half bar of 4/4, or
/// over a whole shorter bar.
List<List<int>> beamGroups(
  OpeningNotes opening,
  List<OpeningEvent> bar,
  List<double> onsets,
) {
  final beat = opening.beatQuarters;
  int windowOf(int i, double length) => ((onsets[i] + _tick) / length).floor();
  bool beams(int i) => !bar[i].isRest && bar[i].value >= 8;
  final groups = <List<int>>[];
  for (var i = 0; i < bar.length; i++) {
    if (bar[i].isRest) continue;
    final last = groups.lastOrNull;
    final joins =
        last != null &&
        last.last == i - 1 &&
        beams(i) &&
        beams(i - 1) &&
        windowOf(i, beat) == windowOf(i - 1, beat);
    joins ? last.add(i) : groups.add([i]);
  }
  if (opening.beatType != 4 || opening.beats > 4) return groups;
  final wide = opening.beats == 4 ? 2.0 : opening.barQuarters;
  bool plain(List<int> g) =>
      g.every((i) => bar[i].value == 8 && bar[i].dots == 0 && !bar[i].isTuplet);
  final merged = <List<int>>[];
  for (final group in groups) {
    final last = merged.lastOrNull;
    final joins =
        last != null &&
        last.last == group.first - 1 &&
        plain(last) &&
        plain(group) &&
        windowOf(last.first, wide) == windowOf(group.first, wide);
    joins ? last.addAll(group) : merged.add([...group]);
  }
  return merged;
}

/// Stem side and length of [notes]; `null` for a note without a stem. Without
/// [up], the side follows the middle line.
PlacedGroup? _stemmed(List<PlacedEvent> notes, {bool? up, double? reach}) {
  if (notes.first.event.value <= 1) return null;
  final highest = notes.map((e) => e.highest).reduce(math.min);
  final lowest = notes.map((e) => e.lowest).reduce(math.max);
  final average =
      notes.fold(0.0, (sum, e) => sum + e.highest + e.lowest) /
      (2 * notes.length);
  final upwards = up ?? average > 2;
  final beams = notes.map((e) => beamCount(e.event.value)).reduce(math.max);
  final length = (notes.length > 1 ? 3.0 : 3.3) + math.max(0, beams - 2) * .75;
  final free = upwards ? highest - length : lowest + length;
  return PlacedGroup(
    notes,
    up: upwards,
    stemEnd: reach == null
        ? free
        : (upwards
              ? math.min(reach, highest - 2.5)
              : math.max(reach, lowest + 2.5)),
  );
}

/// One number per complete tuplet, on the side of its stems.
List<PlacedTuplet> _tuplets(List<PlacedEvent> bar, List<PlacedGroup> groups) {
  final tuplets = <PlacedTuplet>[];
  var run = <PlacedEvent>[];
  void close() {
    if (run.length > 1) {
      final inside = [
        for (final g in groups)
          if (g.events.any(run.contains)) g,
      ];
      final above = inside.isEmpty || inside.first.up;
      final ends = [
        for (final g in inside) g.stemEnd,
        for (final e in run) above ? e.highest : e.lowest,
      ];
      tuplets.add(
        PlacedTuplet(
          number: run.first.event.actual,
          from: run.first.x,
          to: run.last.x,
          y: above ? ends.reduce(math.min) - 1.1 : ends.reduce(math.max) + 1.1,
          above: above,
          beamed:
              inside.length == 1 && inside.single.events.length == run.length,
        ),
      );
    }
    run = [];
  }

  for (final placed in bar) {
    final event = placed.event;
    if (!event.isTuplet || event.fillsBar) {
      close();
      continue;
    }
    if (run.isNotEmpty && run.first.event.actual != event.actual) close();
    run.add(placed);
    // Complete once its notes make a whole number of `actual` shortest ones.
    final shortest = run.map((e) => e.event.quarters).reduce(math.min);
    final count = run.fold(0.0, (sum, e) => sum + e.event.quarters) / shortest;
    final sets = count / event.actual;
    if (sets > 1 - _tick && (sets - sets.round()).abs() < _tick * 10) close();
  }
  close();
  return tuplets;
}

// ---------------------------------------------------------------- drums

/// Hits of both voices share their columns, spaced by time.
_Placed _drums(OpeningNotes opening, double from, double to, double s) {
  final voices = [
    for (final v in opening.voices) [for (final bar in v) ...bar],
  ];
  final lengths = [
    for (final v in voices) v.fold(0.0, (sum, e) => sum + e.quarters),
  ];
  final first = math.max(0.0, opening.barQuarters - lengths.reduce(math.max));
  final onsets = [
    for (final v in voices) _onsets(opening, v, isFirst: false, first: first),
  ];
  final end = first + lengths.reduce(math.max);
  final columns = <double>[];
  for (final onset in onsets.expand((o) => o).toList()..sort()) {
    if (columns.isEmpty || onset - columns.last > _tick) columns.add(onset);
  }
  // Fewer columns when they do not fit: cut at a beat, then anywhere.
  for (final onBeat in [true, false]) {
    for (var kept = columns.length; kept > 0; kept--) {
      final cut = kept == columns.length ? end : columns[kept];
      if (onBeat && kept < columns.length && !_isBeat(opening, cut)) continue;
      final widths = shareWidth([
        for (var i = 0; i < kept; i++)
          (
            weight: (i + 1 < kept ? columns[i + 1] : cut) - columns[i],
            min: s * 1.2,
          ),
      ], to - from);
      if (widths == null) continue;
      var x = from + s * .6;
      final at = <double>[];
      for (final w in widths) {
        at.add(x);
        x += w;
      }
      return (
        voices: [
          for (final (v, voice) in voices.indexed)
            _drumVoice(
              opening,
              voice,
              onsets[v],
              cut,
              (onset) =>
                  at[columns.indexWhere((c) => (c - onset).abs() < _tick)],
              feet: v == 1,
              alone: voices.length == 1,
            ),
        ],
        // Between two bars, half a column before the next hit.
        barlines: [
          if (opening.barQuarters > 0)
            for (var i = 1; i < kept; i++)
              if (_startsBar(opening, columns[i]))
                (at[i] + math.max(at[i - 1], at[i] - s * 2.4)) / 2,
        ],
      );
    }
  }
  return (voices: const [], barlines: const []);
}

bool _startsBar(OpeningNotes opening, double onset) {
  final bars = onset / opening.barQuarters;
  return (bars - bars.round()).abs() < _tick;
}

/// F4, where the bass drum is written. What stands there or lower is played by a
/// foot when one voice holds everything.
const _bassDrumDegree = 31;

const _noneLeft = -1;
const _allLeft = 1000;

PlacedVoice _drumVoice(
  OpeningNotes opening,
  List<OpeningEvent> voice,
  List<double> onsets,
  double cut,
  double Function(double onset) xOf, {
  required bool feet,
  required bool alone,
}) {
  final kept = [
    for (final (i, onset) in onsets.indexed)
      if (onset < cut - _tick) i,
  ];
  final placed = [
    for (final i in kept)
      _place(
        opening,
        voice[i],
        x: xOf(onsets[i]),
        onset: onsets[i],
        leftUpTo: feet ? _allLeft : (alone ? _bassDrumDegree : _noneLeft),
      ),
  ];
  final groups = [
    for (final indexes in beamGroups(
      opening,
      [for (final i in kept) voice[i]],
      [for (final i in kept) onsets[i]],
    ))
      ?_stemmed(
        [for (final i in indexes) placed[i]],
        up: !feet,
        reach: feet ? 6.6 : -4,
      ),
  ];
  return PlacedVoice(
    // The silences of the feet are not drawn, as in the approved drawings.
    events: feet
        ? [
            for (final e in placed)
              if (!e.event.isRest) e,
          ]
        : placed,
    groups: groups,
    tuplets: _tuplets(placed, groups),
  );
}
