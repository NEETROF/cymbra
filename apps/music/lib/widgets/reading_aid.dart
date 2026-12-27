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

import 'package:flutter/material.dart';

import '../state/note_label.dart';
import '../state/player_data.dart';

/// The awaited notes and their names, by pitch.
Map<int, String> expectedNoteNames(
  PlayerData data, {
  required bool solfege,
  required bool frenchRe,
}) {
  final notes = data.expectedNotes;
  if (notes.isEmpty) return const {};

  // The key signature is only consulted for notes with no written spelling, and
  // then it is the one in force at that point in the piece.
  final measure = data.measureAt(notes.first.startMs.toDouble());
  final fifths =
      (measure != null && measure.index < data.measureKeyFifths.length)
      ? data.measureKeyFifths[measure.index]
      : data.keyFifths;

  return {
    for (final n in notes)
      n.pitch: noteLabel(
        n,
        solfege: solfege,
        frenchRe: frenchRe,
        keyFifths: fifths,
      ),
  };
}

/// The names the reading aid writes on the keys, by pitch; empty when it has
/// nothing to say.
///
/// Nothing unless a note is awaited with the playhead still, before the piece
/// starts or at a Wait Mode gate: that is the one moment where nothing the aid
/// draws can compete with a moving score. Pure, so the display rules are
/// host-testable.
Map<int, String> readingAidNames(
  PlayerData data, {
  required bool solfege,
  required bool frenchRe,
}) {
  if (data.readingAid == NoteReadingAid.off) return const {};
  if (!data.armed && (!data.waitMode || !data.blocked)) return const {};
  // Never on a percussion score, now that its gate can block at all (change:
  // add-drum-scoring): the aid names a *pitch*, and a General MIDI percussion
  // number has none — "D♯2" for a snare would be a wrong answer, not a hint.
  // The pad strip's expected outline is the drum score's reading aid.
  if (data.isPercussion) return const {};
  return {
    for (final o in data.optionalNotes)
      o.note.pitch: o.note.name.label(solfege: solfege, frenchRe: frenchRe),
    ...expectedNoteNames(data, solfege: solfege, frenchRe: frenchRe),
  };
}

/// Whether the app's active language names notes in solfège, and whether it
/// writes `Ré` (French) rather than `Re` (Spanish, Italian).
({bool solfege, bool frenchRe}) namingConventionOf(BuildContext context) {
  final lang = Localizations.localeOf(context).languageCode;
  return (solfege: lang != 'en', frenchRe: lang == 'fr');
}
