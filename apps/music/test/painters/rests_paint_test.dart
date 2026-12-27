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
import 'package:music/notation/opening_notes.dart';
import 'package:music/painters/excerpt_painter.dart';
import 'package:music/painters/notation_palette.dart';
import 'package:music/painters/opening_notes_layout.dart';
import 'package:music/painters/partition_painter.dart';
import 'package:music/painters/partition_spacing.dart';
import 'package:music/painters/smufl.dart';
import 'package:music/painters/staff_hit_index.dart';
import 'package:music/painters/staff_painter.dart';
import 'package:music/src/rust/api/musicxml.dart';
import 'package:music/state/notation_playback.dart';
import 'package:music/state/run_review.dart';
import 'package:music/theme/cymbra_tokens.dart';

import '../support/notation_fakes.dart';
import '../support/test_fonts.dart';

const _size = Size(900, 420);
const _types = ['quarter', 'eighth', '16th', '32nd', '64th', '128th'];

/// One bar: a note, then a rest of each value, well apart.
ScoreDocument _document({bool drums = false}) {
  const time = TimeSignature(beats: 7, beatType: 4);
  return ScoreDocument(
    tempoMap: const [],
    instruments: const [],
    playOrder: const [],
    meta: const ScoreMeta(title: 'Rests', composer: 'Tester'),
    staves: 1,
    attributes: Attributes(
      divisions: 32,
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
      NotationMeasure(
        repeats: noRepeats,
        index: 0,
        clefs: const [],
        keyFifths: 0,
        time: time,
        minWidth: 700,
        columns: const [],
        directions: const [],
        notes: [
          noteEvent(
            pitch: drums ? null : const Pitch(step: 'C', octave: 5, alter: 0),
            unpitched: drums
                ? const Unpitched(
                    displayStep: 'C',
                    displayOctave: 5,
                    gmNumber: 38,
                    headClass: HeadClass.oval,
                  )
                : null,
            durationDivisions: 32,
          ),
          for (final (i, type) in _types.indexed)
            noteEvent(
              isRest: true,
              noteType: type,
              dots: type == '32nd' ? 1 : 0,
              positionDivisions: (i + 1) * 32,
              durationDivisions: 32 >> i,
            ),
        ],
      ),
    ],
  );
}

StaffPainter _staff({bool drums = false, StaffHitIndex? hits}) {
  final playback = notationToTimedNotes(_document(drums: drums));
  return StaffPainter(
    notes: playback.notes,
    rests: playback.rests,
    elapsedMs: 0,
    activeNotes: const {},
    bpm: playback.bpm,
    songEndMs: playback.songEndMs,
    measureStartMs: const [0],
    lookAheadMs: playback.songEndMs,
    timeOriginFraction: .15,
    showPlayhead: false,
    palette: NotationPalette.paper,
    hitIndex: hits,
  );
}

PartitionPainter _page({bool drums = false, StaffHitIndex? hits}) =>
    PartitionPainter(
      document: _document(drums: drums),
      systems: [
        System(measures: Uint32List.fromList([0]), staves: 1),
      ],
      palette: NotationPalette.paper,
      hitIndex: hits,
    );

ExcerptPainter _excerpt() {
  final playback = notationToTimedNotes(_document());
  return ExcerptPainter(
    score: ReplayScore(
      notes: playback.notes,
      rests: playback.rests,
      bpm: playback.bpm,
      songEndMs: playback.songEndMs,
      keyFifths: 0,
      beats: 7,
      beatType: 4,
      measureStartMs: const [0],
    ),
    slots: const [0],
    tokens: CymbraTokens.light,
  );
}

void main() {
  setUpAll(loadBravura);

  test('a rest has the sign of its written type', () {
    expect(
      [
        for (final t in ['whole', 'half', ..._types]) restGlyphOf(t),
      ],
      [
        for (var code = 0xE4E3; code <= 0xE4EA; code++)
          String.fromCharCode(code),
      ],
    );
    // The type wins over the length.
    expect(restGlyphOf('32nd', quarters: 4), Smufl.rest32nd);
  });

  test('without a type its length tells the sign', () {
    expect(
      [
        for (final q in [4.0, 2.0, 1.0, .5, .25, .125, .0625, .03125])
          restGlyphOf(null, quarters: q),
      ],
      [
        for (var code = 0xE4E3; code <= 0xE4EA; code++)
          String.fromCharCode(code),
      ],
    );
    expect(restGlyphOf(null, quarters: 1 / 6), Smufl.rest16th);
    expect(restGlyphOf(null), Smufl.restQuarter);
    expect(restGlyphOf('unknown', quarters: 4), Smufl.restQuarter);
  });

  testWidgets('the known size of each rest is the one of the font', (
    tester,
  ) async {
    await tester.runAsync(() async {
      for (final type in ['whole', 'half', ..._types]) {
        final sign = restGlyphOf(type);
        final recorder = ui.PictureRecorder();
        Smufl.draw(
          Canvas(recorder),
          sign,
          200,
          200,
          40,
          Colors.black,
          centerX: true,
        );
        final image = await recorder.endRecording().toImage(400, 400);
        final bytes = (await image.toByteData())!;
        Rect? ink;
        for (var y = 0; y < 400; y++) {
          for (var x = 0; x < 400; x++) {
            if (bytes.getUint8((y * 400 + x) * 4 + 3) < 128) continue;
            final dot = Rect.fromLTWH(x.toDouble(), y.toDouble(), 1, 1);
            ink = ink?.expandToInclude(dot) ?? dot;
          }
        }
        final known = restInk(sign, const Offset(200, 200), 40);
        expect(ink!.top, closeTo(known.top, 2), reason: type);
        expect(ink.bottom, closeTo(known.bottom, 2), reason: type);
        expect(ink.width, closeTo(known.width, 3), reason: type);
      }
    });
  });

  for (final (name, paint) in [
    ('staff', (StaffHitIndex i) => _staff(hits: i)),
    ('page', (StaffHitIndex i) => _page(hits: i)),
    ('drum staff', (StaffHitIndex i) => _staff(drums: true, hits: i)),
    ('drum page', (StaffHitIndex i) => _page(drums: true, hits: i)),
  ]) {
    test('$name: a press finds a short rest over its whole height', () {
      final index = StaffHitIndex();
      paint(index).paint(Canvas(ui.PictureRecorder()), _size);
      final zones = [
        for (final e in index.entries)
          if (e.descriptor.kind == SymbolKind.rest) e.region,
      ];
      expect(zones, hasLength(_types.length));
      // The eighth rest keeps the zone of a finger, 1.6 space wide.
      final space = zones[1].width / 1.6;
      expect(zones[3].bottom - zones[1].bottom, closeTo(.99 * space, .5));
      expect(zones[4].bottom - zones[3].bottom, closeTo(1.01 * space, .5));
      expect(zones[3].top - zones[5].top, closeTo(1.06 * space, .5));
    });
  }

  test('a short rest keeps its dot past its sign', () {
    final index = StaffHitIndex();
    _staff(hits: index).paint(Canvas(ui.PictureRecorder()), _size);
    Rect zone(SymbolKind kind, int i) => index.entries
        .where((e) => e.descriptor.kind == kind)
        .elementAt(i)
        .region;
    final rest = zone(SymbolKind.rest, 3);
    final space = zone(SymbolKind.rest, 1).width / 1.6;
    final dot = zone(SymbolKind.augmentationDot, 0);
    expect(dot.left, closeTo(rest.center.dx + .73 * space, .5));
  });

  test('a home card makes room for the rests that leave the staff', () {
    OpeningLayout layOut(String rest) => layOutOpening(
      OpeningNotes.tryParse('1 G2 0 4/4 B4/4 $rest B4/4')!,
      const Size(231, 60),
      8.2,
    );
    expect(layOut('r/64').space, lessThanOrEqualTo(layOut('r/16').space));
    final short = layOut('r/64');
    expect(short.top + 5.01 * short.space, lessThanOrEqualTo(60));
  });

  for (final (name, build) in <(String, CustomPainter Function())>[
    ('staff', _staff),
    ('page', _page),
    ('excerpt', _excerpt),
    ('drum_staff', () => _staff(drums: true)),
    ('drum_page', () => _page(drums: true)),
  ]) {
    testWidgets('$name: every rest', tags: 'golden', (tester) async {
      tester.view
        ..physicalSize = _size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ColoredBox(
          color: const Color(0xFFFBF7EE),
          child: CustomPaint(size: _size, painter: build()),
        ),
      );
      await expectLater(
        find.byType(ColoredBox),
        matchesGoldenFile('goldens/rests_$name.png'),
      );
    });
  }
}
