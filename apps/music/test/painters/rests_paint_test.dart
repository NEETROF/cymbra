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

NoteEvent _head({required bool drums, int position = 0}) => noteEvent(
  pitch: drums ? null : const Pitch(step: 'C', octave: 5, alter: 0),
  unpitched: drums
      ? const Unpitched(
          displayStep: 'C',
          displayOctave: 5,
          gmNumber: 38,
          headClass: HeadClass.oval,
        )
      : null,
  positionDivisions: position,
  durationDivisions: 32,
);

/// One bar: a note, then a rest of each value, well apart.
ScoreDocument _document({bool drums = false}) =>
    _score(const TimeSignature(beats: 7, beatType: 4), [
      [
        _head(drums: drums),
        for (final (i, type) in _types.indexed)
          noteEvent(
            isRest: true,
            noteType: type,
            dots: type == '32nd' ? 1 : 0,
            positionDivisions: (i + 1) * 32,
            durationDivisions: 32 >> i,
          ),
      ],
    ], drums: drums);

/// Two bars of three beats: a note and a quarter rest, then a rest without a
/// written value that fills the bar.
ScoreDocument _emptyBar({bool drums = false}) =>
    _score(const TimeSignature(beats: 3, beatType: 4), [
      [
        _head(drums: drums),
        noteEvent(isRest: true, positionDivisions: 32, durationDivisions: 32),
        _head(drums: drums, position: 64),
      ],
      [noteEvent(isRest: true, noteType: null, durationDivisions: 96)],
    ], drums: drums);

ScoreDocument _score(
  TimeSignature time,
  List<List<NoteEvent>> bars, {
  bool drums = false,
}) {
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
      for (final (index, notes) in bars.indexed)
        NotationMeasure(
          repeats: noRepeats,
          index: index,
          clefs: const [],
          keyFifths: 0,
          time: time,
          minWidth: 700 / bars.length,
          columns: const [],
          directions: const [],
          notes: notes,
        ),
    ],
  );
}

StaffPainter _staff({
  bool drums = false,
  StaffHitIndex? hits,
  ScoreDocument? document,
}) {
  final playback = notationToTimedNotes(document ?? _document(drums: drums));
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

PartitionPainter _page({
  bool drums = false,
  StaffHitIndex? hits,
  ScoreDocument? document,
}) {
  final shown = document ?? _document(drums: drums);
  return PartitionPainter(
    document: shown,
    systems: [
      System(
        measures: Uint32List.fromList([
          for (var i = 0; i < shown.measures.length; i++) i,
        ]),
        staves: 1,
      ),
    ],
    palette: NotationPalette.paper,
    hitIndex: hits,
  );
}

ExcerptPainter _excerpt([ScoreDocument? document]) {
  final playback = notationToTimedNotes(document ?? _document());
  return ExcerptPainter(
    score: ReplayScore(
      notes: playback.notes,
      rests: playback.rests,
      bpm: playback.bpm,
      songEndMs: playback.songEndMs,
      keyFifths: 0,
      beats: playback.measureTimes.first.beats,
      beatType: 4,
      measureStartMs: playback.measureStartMs,
    ),
    slots: [for (var i = 0; i < playback.measureStartMs.length; i++) i],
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

  group('a rest that fills its bar', () {
    String signOf(NoteEvent rest, int beats, int beatType) {
      final time = TimeSignature(beats: beats, beatType: beatType);
      final playback = notationToTimedNotes(
        _score(time, [
          [_head(drums: false)],
          [rest],
        ]),
      );
      final timed = playback.rests.single;
      expect(timed.fillsMeasure, restFillsMeasure(rest, time, 32));
      return restGlyphOf(
        timed.noteType,
        quarters: timed.quarters,
        fillsMeasure: timed.fillsMeasure,
      );
    }

    NoteEvent rest(int length, {String? type, int position = 0}) => noteEvent(
      isRest: true,
      noteType: type,
      positionDivisions: position,
      durationDivisions: length,
    );

    test('is a whole rest in any metre', () {
      for (final (beats, beatType) in [
        (2, 4),
        (3, 4),
        (4, 4),
        (5, 4),
        (6, 8),
        (3, 8),
      ]) {
        final length = 128 * beats ~/ beatType;
        expect(
          signOf(rest(length), beats, beatType),
          Smufl.restWhole,
          reason: '$beats/$beatType',
        );
      }
    });

    test('is told by the file, or by a whole rest as long as the bar', () {
      bool fills(NoteEvent rest, int beats, int beatType) => restFillsMeasure(
        rest,
        TimeSignature(beats: beats, beatType: beatType),
        32,
      );
      expect(fills(rest(96, type: 'whole'), 3, 4), isTrue);
      expect(fills(rest(128, type: 'whole'), 4, 4), isTrue);
      // Four beats of a longer bar, first or last, and a written half rest.
      expect(fills(rest(128, type: 'whole'), 6, 4), isFalse);
      expect(fills(rest(128, type: 'whole', position: 64), 6, 4), isFalse);
      expect(fills(rest(64, type: 'half'), 2, 4), isFalse);
      // The file marks it, whatever the value and in a pickup too.
      final marked = noteEvent(
        isRest: true,
        isMeasureRest: true,
        noteType: 'half',
        durationDivisions: 32,
      );
      expect(fills(marked, 4, 4), isTrue);
      expect(signOf(marked, 4, 4), Smufl.restWhole);
    });

    test('and any other rest keeps the sign of its value', () {
      // In the middle of a bar, in a pickup, and with a written value.
      expect(signOf(rest(64, position: 32), 4, 4), Smufl.restHalf);
      expect(signOf(rest(64), 4, 4), Smufl.restHalf);
      expect(signOf(rest(32), 3, 4), Smufl.restQuarter);
      expect(signOf(rest(64, type: 'half'), 2, 4), Smufl.restHalf);
    });

    for (final (name, paint) in [
      ('staff', (StaffHitIndex i) => _staff(hits: i, document: _emptyBar())),
      ('page', (StaffHitIndex i) => _page(hits: i, document: _emptyBar())),
      (
        'drum staff',
        (StaffHitIndex i) => _staff(hits: i, document: _emptyBar(drums: true)),
      ),
      (
        'drum page',
        (StaffHitIndex i) => _page(hits: i, document: _emptyBar(drums: true)),
      ),
    ]) {
      test('$name: hangs from the fourth line', () {
        final index = StaffHitIndex();
        paint(index).paint(Canvas(ui.PictureRecorder()), _size);
        final [quarter, whole] = [
          for (final e in index.entries)
            if (e.descriptor.kind == SymbolKind.rest) e.region,
        ];
        final space = quarter.width / 1.6;
        // The quarter rest stands on the middle line.
        final middle =
            quarter.top -
            restPressZone(Smufl.restQuarter, Offset.zero, space).top;
        expect(
          whole.top,
          closeTo(
            restPressZone(
              Smufl.restWhole,
              Offset(0, middle - space),
              space,
            ).top,
            .01,
          ),
        );
      });
    }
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

  test('the dots of a rest stand past its sign, in a space', () {
    const origin = Offset(100, 100);
    for (final type in ['whole', 'half', ..._types]) {
      final sign = restGlyphOf(type);
      final bare = restInk(sign, origin, 10);
      Rect zone(int dots) => drawRestDots(
        Canvas(ui.PictureRecorder()),
        sign,
        origin,
        10,
        dots,
        Colors.black,
      )!;
      expect(zone(1).left + 3, greaterThanOrEqualTo(bare.right));
      // The rest stands on a line: half a space away is a space.
      expect(
        zone(1).top + 6,
        closeTo(type == 'whole' ? 105 : 95, .01),
        reason: type,
      );
      expect(zone(2).width - zone(1).width, closeTo(5, .01));
      // What another voice has to avoid.
      final one = restInk(sign, origin, 10, dots: 1);
      final two = restInk(sign, origin, 10, dots: 2);
      expect(one.right, greaterThan(bare.right));
      expect(two.right - one.right, closeTo(5, .01));
      expect(one.left, bare.left);
    }
    expect(
      drawRestDots(
        Canvas(ui.PictureRecorder()),
        Smufl.restHalf,
        origin,
        10,
        0,
        Colors.black,
      ),
      isNull,
    );
  });

  for (final (name, paint) in [
    ('staff', (StaffHitIndex i) => _staff(hits: i)),
    ('page', (StaffHitIndex i) => _page(hits: i)),
    ('drum page', (StaffHitIndex i) => _page(drums: true, hits: i)),
  ]) {
    test('$name: a short rest keeps its dot past its sign', () {
      final index = StaffHitIndex();
      paint(index).paint(Canvas(ui.PictureRecorder()), _size);
      Rect zone(SymbolKind kind, int i) => index.entries
          .where((e) => e.descriptor.kind == kind)
          .elementAt(i)
          .region;
      final rest = zone(SymbolKind.rest, 3);
      final space = zone(SymbolKind.rest, 1).width / 1.6;
      final dot = zone(SymbolKind.augmentationDot, 0);
      expect(dot.left, closeTo(rest.center.dx + .73 * space, .5));
    });
  }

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
    ('empty_bar_staff', () => _staff(document: _emptyBar())),
    ('empty_bar_page', () => _page(document: _emptyBar())),
    ('empty_bar_excerpt', () => _excerpt(_emptyBar())),
    ('empty_bar_drum_page', () => _page(document: _emptyBar(drums: true))),
  ]) {
    testWidgets('$name: rests', tags: 'golden', (tester) async {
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
