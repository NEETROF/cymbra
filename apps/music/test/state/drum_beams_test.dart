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
import 'package:music/src/rust/api/musicxml.dart';
import 'package:music/state/drum_beams.dart';

import '../support/notation_fakes.dart';

const _hat = Unpitched(
  displayStep: 'G',
  displayOctave: 5,
  gmNumber: 42,
  headClass: HeadClass.x,
);

NoteEvent _stroke(
  int at,
  int length,
  String type, {
  int voice = 1,
  bool isRest = false,
}) => noteEvent(
  positionDivisions: at,
  durationDivisions: length,
  noteType: type,
  voice: voice,
  isRest: isRest,
  unpitched: isRest ? null : _hat,
);

ScoreDocument _withNotes(List<NoteEvent> notes, {TimeSignature? time}) {
  final model = sampleOpenGrooveDocument();
  final bar = model.measures.first;
  return ScoreDocument(
    meta: model.meta,
    staves: 1,
    attributes: model.attributes,
    instruments: model.instruments,
    playOrder: const [],
    tempoMap: model.tempoMap,
    mainTempo: model.mainTempo,
    measures: [
      NotationMeasure(
        index: 0,
        notes: notes,
        directions: const [],
        clefs: const [],
        keyFifths: 0,
        time: time ?? bar.time,
        minWidth: bar.minWidth,
        columns: const [],
        repeats: bar.repeats,
      ),
    ],
  );
}

/// The onsets under each beam of [voice], in the first measure.
List<List<int>> _groups(ScoreDocument document, {int voice = 1}) {
  final groups = <List<int>>[];
  for (final n in document.measures.first.notes) {
    if (n.voice != voice || n.isChord || n.beams.isEmpty) continue;
    if (n.beams.single == BeamState.begin) groups.add([]);
    groups.last.add(n.positionDivisions);
  }
  return groups;
}

void main() {
  test('eighths are joined by half measure, each limb on its own', () {
    final document = withDrumBeams(sampleOpenGrooveDocument());
    expect(_groups(document), [
      [4, 6],
      [8, 10, 12, 14],
    ]);
    expect(_groups(document, voice: 2), [
      [8, 10],
    ]);
    // What is struck with a beamed note hangs from the same beam.
    final snare = document.measures.first.notes.firstWhere(
      (n) => n.isChord && n.positionDivisions == 4,
    );
    expect(snare.beams, [BeamState.begin]);
    expect(document.meta.title, 'Groove ouvert');
  });

  test('sixteenths are joined by beat, and a silence breaks the beam', () {
    expect(
      _groups(
        withDrumBeams(
          _withNotes([
            for (var i = 0; i < 8; i++) _stroke(i, 1, '16th'),
            _stroke(8, 2, 'eighth'),
            _stroke(10, 2, 'eighth', isRest: true),
            _stroke(12, 2, 'eighth'),
            _stroke(14, 2, 'eighth'),
          ]),
        ),
      ),
      [
        [0, 1, 2, 3],
        [4, 5, 6, 7],
        [12, 14],
      ],
    );
  });

  test('in 6/8 three eighths go together', () {
    expect(
      _groups(
        withDrumBeams(
          _withNotes([
            for (var i = 0; i < 6; i++) _stroke(i * 2, 2, 'eighth'),
          ], time: const TimeSignature(beats: 6, beatType: 8)),
        ),
      ),
      [
        [0, 2, 4],
        [6, 8, 10],
      ],
    );
  });

  test('the beams of the file, and the piano, are left alone', () {
    final piano = sampleTieSlurDocument();
    expect(withDrumBeams(piano), same(piano));
    final written = withDrumBeams(sampleOpenGrooveDocument());
    expect(withDrumBeams(written), same(written));
  });
}
