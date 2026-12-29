import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/painters/notation_palette.dart';
import 'package:music/painters/partition_painter.dart';
import 'package:music/painters/staff_hit_index.dart';
import 'package:music/painters/staff_painter.dart';
import 'package:music/src/rust/api/musicxml.dart';
import 'package:music/state/notation_playback.dart';

import '../support/notation_fakes.dart';
import '../support/test_fonts.dart';

const _size = Size(800, 420);

NoteEvent _rest(
  int length, {
  String? type,
  int voice = 1,
  int position = 0,
  bool marked = false,
}) => noteEvent(
  isRest: true,
  noteType: type,
  voice: voice,
  positionDivisions: position,
  durationDivisions: length,
  isMeasureRest: marked,
);

NoteEvent _quarter(int position, {bool drums = false, String? accidental}) =>
    noteEvent(
      positionDivisions: position,
      pitch: drums ? null : const Pitch(step: 'C', octave: 5, alter: 0),
      accidental: accidental,
      unpitched: drums
          ? const Unpitched(
              displayStep: 'C',
              displayOctave: 5,
              gmNumber: 38,
              headClass: HeadClass.oval,
            )
          : null,
    );

/// A bar of quarters, the [middle] one, and a bar of quarters again, whose first
/// may carry an accidental, which pushes the bar line before it.
ScoreDocument _document(
  List<NoteEvent> middle, {
  int beats = 4,
  bool drums = false,
  String? accidental,
}) {
  final time = TimeSignature(beats: beats, beatType: 4);
  List<NoteEvent> bar([String? first]) => [
    for (var i = 0; i < beats; i++)
      _quarter(i * 4, drums: drums, accidental: i == 0 ? first : null),
  ];
  return ScoreDocument(
    tempoMap: const [],
    instruments: const [],
    playOrder: const [],
    meta: const ScoreMeta(title: 'Empty bar', composer: 'Tester'),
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
      for (final (i, notes) in [bar(), middle, bar(accidental)].indexed)
        NotationMeasure(
          repeats: noRepeats,
          index: i,
          clefs: const [],
          keyFifths: 0,
          time: time,
          minWidth: 240,
          columns: const [],
          directions: const [],
          notes: notes,
        ),
    ],
  );
}

/// The middle of the rests drawn, and of the bar lines, on the page or on the
/// staff at [ms].
({List<double> rests, List<double> bars}) _drawn(
  ScoreDocument document, {
  double? ms,
}) {
  final hits = StaffHitIndex();
  final CustomPainter painter;
  if (ms == null) {
    painter = PartitionPainter(
      document: document,
      systems: [
        System(measures: Uint32List.fromList([0, 1, 2]), staves: 1),
      ],
      palette: NotationPalette.paper,
      hitIndex: hits,
    );
  } else {
    final playback = notationToTimedNotes(document);
    painter = StaffPainter(
      notes: playback.notes,
      rests: playback.rests,
      elapsedMs: ms,
      activeNotes: const {},
      bpm: playback.bpm,
      songEndMs: playback.songEndMs,
      measureStartMs: playback.measureStartMs,
      lookAheadMs: 8000,
      timeOriginFraction: .15,
      showPlayhead: false,
      palette: NotationPalette.paper,
      hitIndex: hits,
    );
  }
  painter.paint(Canvas(ui.PictureRecorder()), _size);
  List<double> middles(SymbolKind kind) => [
    for (final e in hits.entries)
      if (e.descriptor.kind == kind) e.region.center.dx,
  ]..sort();
  return (rests: middles(SymbolKind.rest), bars: middles(SymbolKind.barLine));
}

void main() {
  setUpAll(loadBravura);

  for (final (name, rest, beats) in [
    ('without a value, 4/4', _rest(16), 4),
    ('without a value, 3/4', _rest(12), 3),
    ('written whole, 4/4', _rest(16, type: 'whole'), 4),
    ('written whole, 3/4', _rest(12, type: 'whole'), 3),
    ('marked for the measure', _rest(12, type: 'half', marked: true), 3),
  ]) {
    for (final drums in [false, true]) {
      final on = drums ? ', drums' : '';
      final document = _document([rest], beats: beats, drums: drums);

      test('$name$on: in the middle of its measure on the page', () {
        final drawn = _drawn(document);
        // The bar lines around the second bar are the last but two and one.
        final [..., left, right, _] = drawn.bars;
        expect(drawn.rests.single, closeTo((left + right) / 2, .5));
      });

      test('$name$on: in the middle of its measure on the staff', () {
        final start = notationToTimedNotes(document).measureStartMs[1];
        final drawn = _drawn(document, ms: start - 500);
        final [left, right, ...] = drawn.bars;
        expect(drawn.rests.single, closeTo((left + right) / 2, .5));
      });
    }
  }

  test('it follows a bar line pushed by an accidental', () {
    final plain = _document([_rest(16)]);
    final sharp = _document([_rest(16)], accidental: 'sharp');
    final a = _drawn(plain, ms: 1500);
    final b = _drawn(sharp, ms: 1500);
    expect(b.bars[1], lessThan(a.bars[1]));
    expect(b.rests.single, closeTo((b.bars[0] + b.bars[1]) / 2, .5));
  });

  test('it scrolls evenly and leaves at the edge like any other sign', () {
    final document = _document([_rest(16)]);
    double? at(double ms) => _drawn(document, ms: ms).rests.singleOrNull;
    final step = at(2000)! - at(2050)!;
    var previous = at(2000)!;
    var gone = 0.0;
    for (var ms = 2050.0; ms < 9000; ms += 50) {
      final x = at(ms);
      if (x == null) {
        gone = ms;
        break;
      }
      expect(previous - x, closeTo(step, .01), reason: '$ms ms');
      previous = x;
    }
    // Its beat has long left the screen when the sign goes behind the clef.
    expect(gone, greaterThan(4000));
    expect(previous, lessThan(75));
  });

  test('a whole rest of a longer bar stays at its beat', () {
    for (final position in [0, 8]) {
      final document = _document([
        _rest(16, type: 'whole', position: position),
        _quarter(position == 0 ? 16 : 0),
        _quarter(position == 0 ? 20 : 4),
      ], beats: 6);
      final page = _drawn(document);
      final staff = _drawn(document, ms: 2500);
      final [..., left, right, _] = page.bars;
      for (final (x, left, right) in [
        (page.rests.single, left, right),
        (staff.rests.single, staff.bars[0], staff.bars[1]),
      ]) {
        expect(x, inInclusiveRange(left, right));
        expect(x, lessThan((left + right) / 2 - 12));
      }
    }
  });

  test('beside another voice it is centred too', () {
    final document = _document([
      for (var i = 0; i < 4; i++) _quarter(i * 4),
      _rest(16, voice: 2),
    ]);
    final page = _drawn(document);
    final [..., left, right, _] = page.bars;
    expect(page.rests.single, closeTo((left + right) / 2, .5));
    final staff = _drawn(document, ms: 1500);
    expect(
      staff.rests.single,
      closeTo((staff.bars[0] + staff.bars[1]) / 2, .5),
    );
  });

  test('two voices silent for the measure share one sign', () {
    final document = _document([_rest(16), _rest(16, type: 'whole', voice: 2)]);
    expect(_drawn(document).rests, hasLength(1));
    expect(_drawn(document, ms: 1500).rests, hasLength(1));
  });
}
