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

final _printed = Expando<ScoreDocument>();

/// [document] without the notes its file marks as not printed, for what draws
/// it. The rests that are not printed stay: they hold the time of their voice.
///
/// Kept with the document, so that asking at every frame costs nothing.
ScoreDocument printedOnly(ScoreDocument document) =>
    _printed[document] ??= _withoutHidden(document);

/// Whether the file asks for [note] to be heard and not shown.
bool isHiddenNote(NoteEvent note) => note.isHidden && !note.isRest;

ScoreDocument _withoutHidden(ScoreDocument document) {
  if (!document.measures.any((m) => m.notes.any(isHiddenNote))) return document;
  return ScoreDocument(
    meta: document.meta,
    staves: document.staves,
    attributes: document.attributes,
    instruments: document.instruments,
    measures: [
      for (final m in document.measures)
        NotationMeasure(
          index: m.index,
          notes: [
            for (final n in m.notes)
              if (!isHiddenNote(n)) n,
          ],
          directions: m.directions,
          clefs: m.clefs,
          keyFifths: m.keyFifths,
          time: m.time,
          minWidth: m.minWidth,
          columns: m.columns,
          repeats: m.repeats,
        ),
    ],
    playOrder: document.playOrder,
    tempoMap: document.tempoMap,
    mainTempo: document.mainTempo,
  );
}
