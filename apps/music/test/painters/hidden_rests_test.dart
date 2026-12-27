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

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/painters/excerpt_painter.dart';
import 'package:music/painters/notation_palette.dart';
import 'package:music/painters/partition_painter.dart';
import 'package:music/painters/staff_hit_index.dart';
import 'package:music/painters/staff_painter.dart';
import 'package:music/src/rust/api/musicxml.dart';
import 'package:music/state/notation_playback.dart';
import 'package:music/state/player_data.dart';
import 'package:music/state/run_review.dart';
import 'package:music/theme/cymbra_tokens.dart';

import '../support/notation_fakes.dart';
import '../support/test_fonts.dart';

const _size = Size(800, 420);

/// Two bars of the first voice, with its own rests, and the [others] of a second
/// voice in both.
ScoreDocument _document(List<NoteEvent> others, {bool drums = false}) {
  const time = TimeSignature(beats: 4, beatType: 4);
  NoteEvent note(int position, {int length = 4}) => noteEvent(
    positionDivisions: position,
    durationDivisions: length,
    noteType: length == 4 ? 'quarter' : 'half',
    pitch: drums ? null : const Pitch(step: 'C', octave: 5, alter: 0),
    unpitched: drums
        ? const Unpitched(
            displayStep: 'C',
            displayOctave: 5,
            gmNumber: 38,
            headClass: HeadClass.oval,
          )
        : null,
  );
  final first = [
    note(0),
    noteEvent(isRest: true, positionDivisions: 4),
    note(8, length: 8),
  ];
  return ScoreDocument(
    tempoMap: const [],
    instruments: const [],
    playOrder: const [],
    meta: const ScoreMeta(title: 'Hidden', composer: 'Tester'),
    staves: 1,
    attributes: Attributes(
      divisions: 4,
      clefs: [
        Clef(
          staff: 1,
          sign: drums ? ClefSign.percussion : ClefSign.g,
          line: 2,
          positionDivisions: 0,
        ),
      ],
      keyFifths: 0,
      time: time,
    ),
    measures: [
      for (var i = 0; i < 2; i++)
        NotationMeasure(
          repeats: noRepeats,
          index: i,
          clefs: const [],
          keyFifths: 0,
          time: time,
          minWidth: 350,
          columns: const [],
          directions: const [],
          notes: [...first, ...others],
        ),
    ],
  );
}

/// What a second voice may carry: rests side by side, or one for the whole bar.
List<NoteEvent> _rests({required bool hidden}) => [
  for (final position in [0, 4])
    noteEvent(
      isRest: true,
      isHidden: hidden,
      voice: 2,
      positionDivisions: position,
    ),
  noteEvent(
    isRest: true,
    isHidden: hidden,
    voice: 2,
    noteType: 'half',
    positionDivisions: 8,
    durationDivisions: 8,
  ),
];

CustomPainter _staff(ScoreDocument document, StaffHitIndex hits) {
  final playback = notationToTimedNotes(document);
  return StaffPainter(
    notes: playback.notes,
    rests: playback.rests,
    elapsedMs: 0,
    activeNotes: const {},
    bpm: playback.bpm,
    songEndMs: playback.songEndMs,
    measureStartMs: playback.measureStartMs,
    lookAheadMs: playback.songEndMs,
    timeOriginFraction: .15,
    showPlayhead: false,
    palette: NotationPalette.paper,
    hitIndex: hits,
  );
}

CustomPainter _page(ScoreDocument document, StaffHitIndex hits) =>
    PartitionPainter(
      document: document,
      systems: [
        System(measures: Uint32List.fromList([0, 1]), staves: 1),
      ],
      palette: NotationPalette.paper,
      hitIndex: hits,
    );

CustomPainter _excerpt(ScoreDocument document, StaffHitIndex _) {
  final playback = notationToTimedNotes(document);
  return ExcerptPainter(
    score: ReplayScore(
      notes: playback.notes,
      rests: playback.rests,
      bpm: playback.bpm,
      songEndMs: playback.songEndMs,
      keyFifths: 0,
      beats: 4,
      beatType: 4,
      measureStartMs: playback.measureStartMs,
    ),
    slots: const [0, 1],
    tokens: CymbraTokens.light,
  );
}

Future<Uint8List> _pixels(CustomPainter painter) async {
  final recorder = ui.PictureRecorder();
  painter.paint(Canvas(recorder), _size);
  final image = await recorder.endRecording().toImage(800, 420);
  return (await image.toByteData())!.buffer.asUint8List();
}

/// A rest the file marks `print-object="no"` takes its time and nothing else.
void main() {
  setUpAll(loadBravura);

  for (final drums in [false, true]) {
    final on = drums ? 'drums' : 'piano';
    final none = _document(const [], drums: drums);
    final hidden = _document(_rests(hidden: true), drums: drums);
    final shown = _document(_rests(hidden: false), drums: drums);

    for (final (view, build) in [
      ('staff', _staff),
      ('page', _page),
      if (!drums) ('excerpt', _excerpt),
    ]) {
      test('$on, $view: as if it were not written', () async {
        final hits = StaffHitIndex();
        final withHidden = await _pixels(build(hidden, hits));
        expect(withHidden, await _pixels(build(none, StaffHitIndex())));
        expect(
          withHidden,
          isNot(await _pixels(build(shown, StaffHitIndex()))),
          reason: 'the same rests are drawn when the file prints them',
        );
        if (view == 'excerpt') return;
        // The two rests of the first voice are still named by a press.
        expect(
          hits.entries.where((e) => e.descriptor.kind == SymbolKind.rest),
          hasLength(2),
        );
      });
    }

    test('$on: the time does not move', () {
      final a = notationToTimedNotes(shown);
      final b = notationToTimedNotes(hidden);
      expect(b.measureStartMs, a.measureStartMs);
      expect(b.songEndMs, a.songEndMs);
      expect(
        [for (final n in b.notes) (n.pitch, n.startMs, n.durationMs)],
        [for (final n in a.notes) (n.pitch, n.startMs, n.durationMs)],
      );
      expect(b.rests, hasLength(2));
      expect(a.rests, hasLength(8));
    });
  }

  // The small notes of a trill, written out for the sound over a printed note.
  for (final drums in [false, true]) {
    final on = drums ? 'drums' : 'piano';
    List<NoteEvent> small({required bool hidden}) => [
      for (var i = 0; i < 8; i++)
        noteEvent(
          isHidden: hidden,
          voice: 2,
          noteType: 'eighth',
          tuplet: const Tuplet(actual: 3, normal: 2),
          positionDivisions: 8 + i,
          durationDivisions: 1,
          pitch: drums
              ? null
              : Pitch(step: i.isEven ? 'D' : 'C', octave: 5, alter: 0),
          unpitched: drums
              ? const Unpitched(
                  displayStep: 'G',
                  displayOctave: 5,
                  gmNumber: 42,
                  headClass: HeadClass.x,
                )
              : null,
        ),
    ];
    final none = _document(const [], drums: drums);
    final hidden = _document(small(hidden: true), drums: drums);

    for (final (view, build) in [
      ('staff', _staff),
      ('page', _page),
      if (!drums) ('excerpt', _excerpt),
    ]) {
      test('$on, $view: notes that are not printed are not drawn', () async {
        final painted = await _pixels(build(hidden, StaffHitIndex()));
        expect(painted, await _pixels(build(none, StaffHitIndex())));
        expect(
          painted,
          isNot(
            await _pixels(
              build(
                _document(small(hidden: false), drums: drums),
                StaffHitIndex(),
              ),
            ),
          ),
        );
      });
    }

    test('$on: they are kept apart, for the sound', () {
      final a = notationToTimedNotes(none);
      final b = notationToTimedNotes(hidden);
      expect(b.notes, hasLength(a.notes.length));
      expect(a.hiddenNotes, isEmpty);
      expect(b.hiddenNotes, hasLength(16));
      expect(b.songEndMs, a.songEndMs);
    });
  }

  test('a tie to a note that is not printed only prolongs the sound', () {
    NoteEvent held(int position, {required bool hidden, bool start = false}) =>
        noteEvent(
          isHidden: hidden,
          voice: 2,
          positionDivisions: position,
          pitch: const Pitch(step: 'E', octave: 4, alter: 0),
          tieStart: start,
          tieStop: !start,
        );
    DerivedPlayback of(NoteEvent a, NoteEvent b) =>
        notationToTimedNotes(_document([a, b]));
    bool isE(TimedNote n) => n.pitch == 64;

    final shown = of(
      held(0, hidden: false, start: true),
      held(4, hidden: true),
    );
    final note = shown.notes.firstWhere(isE);
    expect(note.durationMs, closeTo(2 * shown.notes.first.durationMs, 1));
    expect(shown.tieContinuations, isEmpty);
    expect(shown.hiddenNotes, isEmpty);

    final after = of(
      held(0, hidden: true, start: true),
      held(4, hidden: false),
    );
    expect(after.notes.where(isE), hasLength(2), reason: 'one in each bar');
    expect(after.hiddenNotes, hasLength(2));

    final both = of(held(0, hidden: true, start: true), held(4, hidden: true));
    expect(both.hiddenNotes, hasLength(2));
    expect(both.hiddenNotes.first.durationMs, note.durationMs);
  });

  test('a hidden silence at the end keeps the piece as long', () {
    ScoreDocument end({required bool hidden}) {
      final document = _document(const []);
      final last = document.measures.last;
      return ScoreDocument(
        tempoMap: document.tempoMap,
        instruments: document.instruments,
        playOrder: document.playOrder,
        meta: document.meta,
        staves: 1,
        attributes: document.attributes,
        measures: [
          document.measures.first,
          NotationMeasure(
            repeats: noRepeats,
            index: 1,
            clefs: const [],
            keyFifths: 0,
            time: last.time,
            minWidth: 350,
            columns: const [],
            directions: const [],
            notes: [
              noteEvent(
                isRest: true,
                isHidden: hidden,
                noteType: null,
                durationDivisions: 16,
              ),
            ],
          ),
        ],
      );
    }

    final hidden = notationToTimedNotes(end(hidden: true));
    expect(
      hidden.songEndMs,
      notationToTimedNotes(end(hidden: false)).songEndMs,
    );
    expect(hidden.rests, hasLength(1));
  });
}
