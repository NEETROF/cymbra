import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/painters/notation_palette.dart';
import 'package:music/painters/staff_hit_index.dart';
import 'package:music/painters/staff_painter.dart';
import 'package:music/state/player_data.dart';
import 'package:music/theme/cymbra_tokens.dart';

import '../support/test_fonts.dart';

/// Scrolling speed (px per second) of a piece with an onset every [gap] ms.
double _speed(int gap, {double? calm}) {
  final hits = _paint(gap, calm: calm);
  return 100000 / (hits.timeAt!(600) - hits.timeAt!(500));
}

/// The middle of the two staves, between their two clefs.
double _middle(StaffHitIndex hits) {
  final clefs = [
    for (final e in hits.entries)
      if (e.descriptor.kind == SymbolKind.clef) e.region,
  ];
  return (clefs.first.center.dy + clefs.last.center.dy) / 2;
}

StaffHitIndex _paint(int gap, {double? calm, double foot = 0}) {
  final hits = StaffHitIndex();
  StaffPainter(
    palette: NotationPalette.drawn(NotationTheme.paper, CymbraTokens.light),
    notes: [
      for (var i = 0; i < 40; i++)
        for (final staff in [1, 2])
          TimedNote(
            pitch: staff == 1 ? 72 : 48,
            startMs: i * gap,
            durationMs: gap,
            staff: staff,
            clefSign: staff == 1 ? 'G' : 'F',
            clefLine: staff == 1 ? 2 : 4,
          ),
    ],
    elapsedMs: 0,
    activeNotes: const {},
    bpm: 60,
    songEndMs: 40.0 * gap,
    lookAheadMs: StaffPainter.sheetLookAheadMs,
    onsetGapMs: gap.toDouble(),
    calmSpeed: calm,
    foot: foot,
    hitIndex: hits,
    timeOriginFraction: .22,
  ).paint(Canvas(ui.PictureRecorder()), const Size(1344, 677));
  return hits;
}

void main() {
  setUpAll(loadBravura);
  const calm = StaffPainter.playerCalmSpeed;

  test('a dense piece is brought down to a speed the eye can follow', () {
    expect(_speed(125), greaterThan(200));
    expect(_speed(125, calm: calm), lessThanOrEqualTo(180.5));
  });

  test('its notes keep apart, however fast it is', () {
    final speed = _speed(60, calm: calm);
    expect(speed, greaterThan(180));
    expect(speed, lessThan(_speed(60)));
  });

  test('a calm piece keeps its speed', () {
    expect(_speed(500, calm: calm), closeTo(_speed(500), .01));
  });

  test('made smaller, the staves stay in the middle of the sheet', () {
    final playing = _middle(_paint(94, calm: calm));
    expect(playing, closeTo(677 * .85 / 2, 25));
    // Still there when the piece starts and the foot of the sheet goes.
    expect(_middle(_paint(94, calm: calm, foot: 90)), closeTo(playing, 1));
  });
}
