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
  final time = measure.time;
  final beat = divisions * 4 ~/ (time.beatType == 0 ? 4 : time.beatType);
  final compound = time.beatType >= 8 && time.beats % 3 == 0;
  final half = measureDivisionsOf(time, divisions) ~/ 2;
  final voices = {for (final n in measure.notes) n.voice};
  for (final voice in voices) {
    final heads = [
      for (final n in measure.notes)
        if (n.voice == voice &&
            !n.isRest &&
            !n.isHidden &&
            !n.isChord &&
            !n.isGrace)
          n,
    ];
    int spanAt(NoteEvent n) {
      if (compound) return 3 * beat;
      if (time.beats != 4 || time.beatType != 4) return beat;
      final start = n.positionDivisions ~/ half * half;
      final plain = heads.every(
        (o) =>
            o.positionDivisions < start ||
            o.positionDivisions >= start + half ||
            beamCountOf(o.noteType) <= 1,
      );
      return plain ? half : beat;
    }

    var run = <NoteEvent>[];
    void close() {
      if (run.length > 1) {
        for (final (i, n) in run.indexed) {
          states[n] = i == 0
              ? BeamState.begin
              : i == run.length - 1
              ? BeamState.end
              : BeamState.continue_;
        }
      }
      run = [];
    }

    for (final n in heads) {
      if (beamCountOf(n.noteType) == 0) {
        close();
        continue;
      }
      if (run.isNotEmpty) {
        final last = run.last;
        final span = spanAt(n);
        if (last.positionDivisions + last.durationDivisions !=
                n.positionDivisions ||
            last.positionDivisions ~/ span != n.positionDivisions ~/ span) {
          close();
        }
      }
      run.add(n);
    }
    close();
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
