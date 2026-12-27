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
import 'package:music/painters/ornament_sign.dart';
import 'package:music/painters/piano_keyboard_painter.dart';
import 'package:music/painters/piano_layout.dart';
import 'package:music/painters/synthesia_painter.dart';
import 'package:music/src/rust/api/musicxml.dart';
import 'package:music/state/notation_playback.dart';
import 'package:music/state/player_data.dart';
import 'package:music/theme/cymbra_tokens.dart';
import 'package:music/theme/play_palette.dart';

import '../support/ornament_fakes.dart';
import '../support/test_fonts.dart';

const _size = Size(1000, 460);
final _layout = PianoLayout(lowPitch: 48, highPitch: 84, width: _size.width);

List<TimedNote> _notes(OrnamentKind? kind) =>
    notationToTimedNotes(trillDocument(kind)).notes;

SynthesiaPainter _cascade(
  OrnamentKind? kind, {
  double at = 1500,
  bool compact = false,
  bool named = true,
}) => SynthesiaPainter(
  palette: PlayPalette.fromTokens(CymbraTokens.dark),
  layout: _layout,
  notes: _notes(kind),
  elapsedMs: at,
  activeNotes: const {},
  lookAheadMs: 3000,
  compact: compact,
  nameOf: named ? (n) => n.pitch == 78 ? 'Fa#' : 'La' : null,
);

Future<Uint32List> _pixels(CustomPainter painter) async {
  final recorder = ui.PictureRecorder();
  painter.paint(Canvas(recorder), _size);
  final image = await recorder.endRecording().toImage(1000, 460);
  return (await image.toByteData())!.buffer.asUint32List();
}

/// The box around what [a] and [b] draw differently, or null. [where] limits the
/// comparison.
Future<Rect?> _difference(
  CustomPainter a,
  CustomPainter b, {
  Rect where = const Rect.fromLTWH(0, 0, 1000, 460),
}) async {
  final (pa, pb) = (await _pixels(a), await _pixels(b));
  Rect? box;
  for (var y = where.top.ceil(); y < where.bottom.floor(); y++) {
    for (var x = where.left.ceil(); x < where.right.floor(); x++) {
      if (pa[y * 1000 + x] == pb[y * 1000 + x]) continue;
      final pixel = Rect.fromLTWH(x.toDouble(), y.toDouble(), 1, 1);
      box = box?.expandToInclude(pixel) ?? pixel;
    }
  }
  return box;
}

void main() {
  setUpAll(loadBravura);

  test('each ornament has its own sign, a mordent up without the stroke', () {
    expect(OrnamentKind.values.map(ornamentGlyph), [
      '\u{E566}',
      '\u{E56C}',
      '\u{E56D}',
      '\u{E567}',
    ]);
  });

  group('the baseline of a sign', () {
    double baseline({
      double noteTop = 60,
      double headY = 100,
      List<Rect> around = const [],
      OrnamentKind kind = OrnamentKind.trill,
    }) => ornamentBaseline(
      kind,
      x: 50,
      headY: headY,
      noteTop: noteTop,
      staffTop: 90,
      around: around,
      staffSpace: 10,
    );

    test('is over the stem, and over the head of a stem going down', () {
      expect(baseline(), closeTo(51.5, .01));
      expect(baseline(noteTop: 95), closeTo(82.5, .01));
    });

    test('is never in the staff', () {
      expect(baseline(noteTop: 125, headY: 130), closeTo(84, .01));
    });

    test('climbs over what is in the way, and nothing else', () {
      const beside = Rect.fromLTRB(200, 20, 240, 60);
      const beam = Rect.fromLTRB(20, 40, 80, 45);
      const higher = Rect.fromLTRB(55, 18, 75, 35);
      expect(baseline(around: const [beside]), closeTo(51.5, .01));
      expect(baseline(around: const [beam]), closeTo(37, .01));
      expect(baseline(around: const [higher, beam]), closeTo(15, .01));
    });

    test('leaves the stroke of the lower mordent clear too', () {
      const beam = Rect.fromLTRB(20, 40, 80, 45);
      final at = baseline(
        around: const [beam],
        kind: OrnamentKind.lowerMordent,
      );
      expect(
        ornamentInk(OrnamentKind.lowerMordent, 50, at, 10).bottom,
        lessThanOrEqualTo(40 - 2.9),
      );
    });
  });

  group('in the cascade', () {
    final fSharp = Rect.fromCenter(
      center: Offset(_layout.centerX(78), 230),
      width: _layout.whiteWidth * .84,
      height: 460,
    );

    test('the sign is inside the note, over its name', () async {
      for (final compact in [true, false]) {
        final sign = await _difference(
          _cascade(OrnamentKind.trill, compact: compact),
          _cascade(null, compact: compact),
          // Clear of the strip, which shows around the note.
          where: Rect.fromLTRB(
            fSharp.center.dx - 14,
            160,
            fSharp.center.dx + 14,
            460,
          ),
        );
        // The note starts 500 ms from the line, and is 1500 ms long.
        const bottom = 460 - 500 * 460 / 3000;
        expect(sign, isNotNull);
        expect(sign!.bottom, lessThan(bottom - (compact ? 20 : 40)));
        expect(sign.top, greaterThan(bottom - 1500 * 460 / 3000));
        expect(sign.left, greaterThan(fSharp.center.dx - 13));
        expect(sign.right, lessThan(fSharp.center.dx + 13));
      }
    });

    test(
      'it is there without the names, and stays while the note is held',
      () async {
        for (final at in [1500.0, 2600.0]) {
          expect(
            await _difference(
              _cascade(OrnamentKind.trill, at: at, named: false),
              _cascade(null, at: at, named: false),
              where: fSharp,
            ),
            isNotNull,
            reason: '$at',
          );
        }
      },
    );

    test(
      'the neighbour has a strip as long as the note, in its lane',
      () async {
        final g = Rect.fromLTRB(
          fSharp.right + 2,
          0,
          _layout.centerX(79) + _layout.whiteWidth / 2,
          460,
        );
        final strip = await _difference(
          _cascade(OrnamentKind.trill),
          _cascade(null),
          where: g,
        );
        expect(strip!.height, closeTo(1500 * 460 / 3000, 4));
        expect(strip.bottom, closeTo(460 - 500 * 460 / 3000, 3));
      },
    );

    test('the lower mordent has it under, a turn has none', () async {
      Future<Rect?> beside(OrnamentKind kind, int pitch) => _difference(
        _cascade(kind),
        _cascade(null),
        where: Rect.fromCenter(
          center: Offset(_layout.centerX(pitch), 230),
          width: 8,
          height: 460,
        ),
      );
      expect(await beside(OrnamentKind.lowerMordent, 76), isNotNull);
      expect(await beside(OrnamentKind.lowerMordent, 79), isNull);
      expect(await beside(OrnamentKind.turn, 76), isNull);
      expect(await beside(OrnamentKind.turn, 79), isNull);
    });
  });

  test(
    'a neighbour key is pale, and green like the others once held',
    () async {
      PianoKeyboardPainter keys({
        Set<int> held = const {},
        Set<int> optional = const {79},
        Set<int> left = const {},
      }) => PianoKeyboardPainter(
        palette: PlayPalette.fromTokens(CymbraTokens.dark),
        layout: _layout,
        activeNotes: held,
        requiredNotes: const {78},
        leftHandNotes: left,
        optionalNotes: optional,
      );
      final palette = PlayPalette.fromTokens(CymbraTokens.dark);
      Future<Color> g(PianoKeyboardPainter painter) async {
        final pixels = await _pixels(painter);
        final p = pixels[400 * 1000 + _layout.centerX(79).round()];
        return Color.fromARGB(p >> 24, p & 255, p >> 8 & 255, p >> 16 & 255);
      }

      expect(await g(keys()), palette.optionalRight);
      expect(
        (await g(keys(left: const {79}))).toARGB32(),
        palette.optionalLeft.toARGB32(),
      );
      expect(await g(keys(held: const {79})), isNot(palette.optionalRight));
      expect(await g(keys(optional: const {})), isNot(palette.optionalRight));
      expect(keys().shouldRepaint(keys(optional: const {})), isTrue);
    },
  );
}
