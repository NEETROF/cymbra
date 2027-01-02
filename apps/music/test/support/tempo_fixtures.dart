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

import 'dart:convert';
import 'dart:io';

import 'package:music/src/rust/api/musicxml.dart';
import 'package:music/state/notation_playback.dart';
import 'package:music/state/player_data.dart';

import 'notation_fakes.dart';

/// The scores of `crates/musicxml-core/testdata/tempo`, shared with the engine's
/// own tests so both derivations of the playback timeline are held to the same
/// times. The app's tests run without the native library, so they read each
/// score as the engine parsed it (`<name>.document.json`).
const tempoFixtures = '../../crates/musicxml-core/testdata/tempo';

Map<String, dynamic> _json(String file) =>
    jsonDecode(File('$tempoFixtures/$file').readAsStringSync())
        as Map<String, dynamic>;

Map<String, dynamic> tempoFixtureExpected(String name) =>
    _json('$name.expected.json');

/// The fixture as the player holds it once loaded.
PlayerData tempoFixturePlayer(String name) {
  final document = tempoFixtureDocument(name);
  final derived = notationToTimedNotes(document);
  return PlayerData(
    title: name,
    notes: derived.notes,
    rests: derived.rests,
    bpm: derived.bpm,
    tempo: derived.tempo,
    beats: document.attributes.time.beats,
    beatType: document.attributes.time.beatType,
    songEndMs: derived.songEndMs,
    measureStartMs: derived.measureStartMs,
    measureTimes: derived.measureTimes,
    writtenMeasureOf: derived.writtenMeasureOf,
  );
}

/// Decodes only what the fixtures use; a field they leave empty is not read.
ScoreDocument tempoFixtureDocument(String name) {
  final d = _json('$name.document.json');
  TimeSignature time(dynamic t) =>
      TimeSignature(beats: t['beats'] as int, beatType: t['beat_type'] as int);
  List<Clef> clefs(dynamic list) => [
    for (final c in list as List)
      Clef(
        staff: c['staff'] as int,
        sign: ClefSign.values.byName((c['sign'] as String).toLowerCase()),
        line: c['line'] as int,
        positionDivisions: c['position_divisions'] as int,
      ),
  ];
  NoteEvent note(dynamic n) => noteEvent(
    staff: n['staff'] as int,
    voice: n['voice'] as int,
    positionDivisions: n['position_divisions'] as int,
    durationDivisions: n['duration_divisions'] as int,
    isRest: n['is_rest'] as bool,
    isChord: n['is_chord'] as bool,
    isGrace: n['is_grace'] as bool,
    noteType: n['note_type'] as String?,
    dots: n['dots'] as int,
    tieStart: n['tie_start'] as bool,
    tieStop: n['tie_stop'] as bool,
    pitch: switch (n['pitch']) {
      null => null,
      final p => Pitch(
        step: p['step'] as String,
        octave: p['octave'] as int,
        alter: p['alter'] as int,
      ),
    },
    unpitched: switch (n['unpitched']) {
      null => null,
      final u => Unpitched(
        displayStep: u['display_step'] as String,
        displayOctave: u['display_octave'] as int,
        gmNumber: u['gm_number'] as int,
        headClass: HeadClass.x,
      ),
    },
    instrumentId: n['instrument_id'] as String?,
    isHidden: n['is_hidden'] as bool,
    isMeasureRest: n['is_measure_rest'] as bool,
  );
  return ScoreDocument(
    meta: ScoreMeta(title: name),
    staves: d['staves'] as int,
    attributes: Attributes(
      divisions: d['attributes']['divisions'] as int,
      clefs: clefs(d['attributes']['clefs']),
      keyFifths: d['attributes']['key_fifths'] as int,
      time: time(d['attributes']['time']),
    ),
    instruments: const [],
    playOrder: [
      for (final p in d['play_order'] as List)
        PlayedMeasure(
          writtenIndex: p['written_index'] as int,
          pass: p['pass'] as int,
        ),
    ],
    tempoMap: [
      for (final t in d['tempo_map'] as List)
        TempoChange(
          measureIndex: t['measure_index'] as int,
          positionDivisions: t['position_divisions'] as int,
          quarterBpm: (t['quarter_bpm'] as num).toDouble(),
        ),
    ],
    mainTempo: d['main_tempo'] as int?,
    measures: [
      for (final m in d['measures'] as List)
        NotationMeasure(
          index: m['index'] as int,
          notes: [for (final n in m['notes'] as List) note(n)],
          directions: const [],
          clefs: clefs(m['clefs']),
          keyFifths: m['key_fifths'] as int,
          time: time(m['time']),
          minWidth: (m['min_width'] as num).toDouble(),
          columns: const [],
          repeats: noRepeats,
        ),
    ],
  );
}
