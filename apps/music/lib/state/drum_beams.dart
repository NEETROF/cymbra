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

import '../painters/beam_groups.dart' show beamCountOf;
import '../src/rust/api/musicxml.dart';
import 'notation_playback.dart' show measureDivisionsOf;

/// Joins the short notes of a drum part under beams when its file writes none:
/// by half measure for plain eighths in 4/4, by beat otherwise. Each voice has
/// its own beams, and the notes struck together share their stem.
///
/// Any other score, and a drum part that has beams, is returned as it is.
ScoreDocument withDrumBeams(ScoreDocument document) {
  var unpitched = false;
  for (final measure in document.measures) {
    for (final note in measure.notes) {
      if (note.pitch != null || note.beams.isNotEmpty) return document;
      unpitched |= note.unpitched != null;
    }
  }
  if (!unpitched) return document;
  final divisions = document.attributes.divisions < 1
      ? 1
      : document.attributes.divisions;
  return ScoreDocument(
    meta: document.meta,
    staves: document.staves,
    attributes: document.attributes,
    instruments: document.instruments,
    measures: [
      for (final measure in document.measures) _beamed(measure, divisions),
    ],
    playOrder: document.playOrder,
    tempoMap: document.tempoMap,
    mainTempo: document.mainTempo,
  );
}

NotationMeasure _beamed(NotationMeasure measure, int divisions) {
  final states = Map<NoteEvent, BeamState>.identity();
  for (final voice in {for (final n in measure.notes) n.voice}) {
    final heads = [
      for (final n in measure.notes)
        if (n.voice == voice && _isHead(n)) n,
    ];
    final spanAt = _spans(measure.time, divisions, heads);
    for (final run in _runs(heads, spanAt)) {
      for (final (i, n) in run.indexed) {
        states[n] = _stateAt(i, run.length);
      }
    }
  }
  if (states.isEmpty) return measure;

  // The notes struck with a beamed one hang from the same beam.
  final columns = {
    for (final n in states.keys) (n.voice, n.positionDivisions): states[n]!,
  };
  return NotationMeasure(
    index: measure.index,
    notes: [
      for (final n in measure.notes)
        if (columns[(n.voice, n.positionDivisions)] case final state?
            when !n.isRest && !n.isHidden && !n.isGrace)
          _withBeam(n, state)
        else
          n,
    ],
    directions: measure.directions,
    clefs: measure.clefs,
    keyFifths: measure.keyFifths,
    time: measure.time,
    minWidth: measure.minWidth,
    columns: measure.columns,
    repeats: measure.repeats,
  );
}

bool _isHead(NoteEvent n) =>
    !n.isRest && !n.isHidden && !n.isChord && !n.isGrace;

BeamState _stateAt(int i, int length) {
  if (i == 0) return BeamState.begin;
  return i == length - 1 ? BeamState.end : BeamState.continue_;
}

/// How long the beam holding a note may be, in divisions: half a bar of 4/4
/// when it has nothing shorter than quavers, else a beat.
int Function(NoteEvent) _spans(
  TimeSignature time,
  int divisions,
  List<NoteEvent> heads,
) {
  final beat = divisions * 4 ~/ (time.beatType == 0 ? 4 : time.beatType);
  if (time.beatType >= 8 && time.beats % 3 == 0) return (_) => 3 * beat;
  if (time.beats != 4 || time.beatType != 4) return (_) => beat;
  final half = measureDivisionsOf(time, divisions) ~/ 2;
  return (n) {
    final start = n.positionDivisions ~/ half * half;
    final plain = heads.every(
      (o) =>
          o.positionDivisions < start ||
          o.positionDivisions >= start + half ||
          beamCountOf(o.noteType) <= 1,
    );
    return plain ? half : beat;
  };
}

/// The notes to beam together: two or more that follow each other without a
/// gap, within one span.
List<List<NoteEvent>> _runs(
  List<NoteEvent> heads,
  int Function(NoteEvent) spanAt,
) {
  final runs = <List<NoteEvent>>[];
  NoteEvent? last;
  for (final n in heads) {
    if (beamCountOf(n.noteType) == 0) {
      last = null;
      continue;
    }
    if (last != null && _follows(last, n, spanAt(n))) {
      runs.last.add(n);
    } else {
      runs.add([n]);
    }
    last = n;
  }
  return [
    for (final run in runs)
      if (run.length > 1) run,
  ];
}

bool _follows(NoteEvent last, NoteEvent n, int span) =>
    last.positionDivisions + last.durationDivisions == n.positionDivisions &&
    last.positionDivisions ~/ span == n.positionDivisions ~/ span;

NoteEvent _withBeam(NoteEvent n, BeamState state) => NoteEvent(
  staff: n.staff,
  voice: n.voice,
  positionDivisions: n.positionDivisions,
  pitch: n.pitch,
  isRest: n.isRest,
  isChord: n.isChord,
  isGrace: n.isGrace,
  durationDivisions: n.durationDivisions,
  noteType: n.noteType,
  dots: n.dots,
  accidental: n.accidental,
  tieStart: n.tieStart,
  tieStop: n.tieStop,
  slurStart: n.slurStart,
  slurStop: n.slurStop,
  tuplet: n.tuplet,
  stem: n.stem,
  beams: [state],
  lyric: n.lyric,
  unpitched: n.unpitched,
  instrumentId: n.instrumentId,
  isHidden: n.isHidden,
  isMeasureRest: n.isMeasureRest,
  ornament: n.ornament,
);
