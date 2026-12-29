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
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/painters/piano_layout.dart';
import 'package:music/painters/synthesia_painter.dart';
import 'package:music/state/player_data.dart';
import 'package:music/theme/cymbra_tokens.dart';
import 'package:music/theme/play_palette.dart';

const double _height = 300;

/// 100 ms are 10 pixels.
const double _window = 3000;

/// Five octaves of white keys, [key] wide each.
PianoLayout _keys(double key) =>
    PianoLayout(lowPitch: 36, highPitch: 96, width: 36 * key);

/// Keeps the shapes and the words, in the order they are painted.
class _Drawn implements Canvas {
  final shapes = <(RRect, Color)>[];

  /// Each word, and the box of its line. Written upwards, its box is turned.
  final words = <Rect>[];
  var turned = 0;
  Offset? _moved;

  @override
  void translate(double dx, double dy) => _moved = Offset(dx, dy);

  @override
  void restore() => _moved = null;

  @override
  void drawRRect(RRect rrect, Paint paint) {
    if (paint.maskFilter == null && paint.style == PaintingStyle.fill) {
      shapes.add((rrect, paint.color));
    }
  }

  @override
  void drawParagraph(Object? paragraph, Offset offset) {
    final p = paragraph! as dynamic;
    final box = offset & Size(p.longestLine as double, p.height as double);
    final at = _moved;
    if (at == null) return words.add(box);
    turned++;
    words.add(
      Rect.fromLTRB(
        at.dx + box.top,
        at.dy - box.right,
        at.dx + box.bottom,
        at.dy - box.left,
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

TimedNote _note(int pitch, int start, [int length = 1000]) =>
    TimedNote(pitch: pitch, startMs: start, durationMs: length);

const _names = {
  60: 'Do',
  61: 'Do♯',
  62: 'Ré',
  64: 'Mi',
  68: 'Sol♯',
  70: 'Si♭♭',
};

void main() {
  final dark = PlayPalette.fromTokens(CymbraTokens.dark);
  final light = PlayPalette.fromTokens(CymbraTokens.light);

  _Drawn draw(
    List<TimedNote> notes, {
    double at = 0,
    double key = 40,
    bool compact = true,
    bool named = true,
    double? opening,
    PlayPalette? palette,
  }) {
    final drawn = _Drawn();
    SynthesiaPainter(
      palette: palette ?? dark,
      layout: _keys(key),
      notes: notes,
      elapsedMs: at,
      activeNotes: const {},
      lookAheadMs: _window,
      compact: compact,
      openingOnsetMs: opening,
      nameOf: named ? (n) => _names[n.pitch]! : null,
      // Every letter is a square: a word is as wide as its letters.
      nameStyle: const TextStyle(fontFamily: 'Ahem'),
    ).paint(drawn, Size(36 * key, _height));
    return drawn;
  }

  double centre(int pitch, [double key = 40]) => _keys(key).centerX(pitch);

  group('on a phone', () {
    test('only what is played and what comes next is named', () {
      final notes = [
        _note(60, 0),
        _note(62, 1000),
        _note(64, 1000),
        _note(60, 2000),
      ];
      final words = draw(notes, at: 200).words;
      expect(words.map((w) => w.center.dx), [
        closeTo(centre(60), .1),
        closeTo(centre(62), .1),
        closeTo(centre(64), .1),
      ]);
    });

    test('before the start, the first notes are the next ones', () {
      final notes = [_note(60, 0), _note(62, 1000)];
      expect(draw(notes, opening: 0).words, hasLength(1));
      expect(draw(notes).words, hasLength(2));
    });
  });

  test('a large screen names every note', () {
    final notes = [for (var i = 0; i < 3; i++) _note(60 + 2 * i, i * 900, 900)];
    expect(draw(notes, compact: false).words, hasLength(3));
  });

  test('names that are off are not written', () {
    expect(draw([_note(60, 0)], named: false).words, isEmpty);
  });

  test('a note is as wide as its key, named or not', () {
    for (final key in [14.0, 19.0, 40.0]) {
      for (final compact in [true, false]) {
        final notes = [_note(60, 100), _note(61, 1200), _note(68, 1200)];
        List<double> widths(bool named) => [
          for (final (shape, color) in draw(
            notes,
            key: key,
            compact: compact,
            named: named,
          ).shapes)
            if (color.toARGB32() == dark.rightHand.toARGB32()) shape.width,
        ];
        expect(widths(true), widths(false));
        expect(widths(true), [
          closeTo(key * .94, .01),
          closeTo(key * .62, .01),
          closeTo(key * .62, .01),
        ]);
      }
    }
  });

  test('the name of a held note stays above the line until it runs out', () {
    for (final compact in [true, false]) {
      final notes = [_note(60, 0, 2000)];
      Rect? word(double at) =>
          draw(notes, at: at, compact: compact).words.firstOrNull;
      final first = word(100)!;
      expect(first.bottom, lessThan(_height));
      for (var at = 200.0; at < 1600; at += 100) {
        expect(word(at), first, reason: '$at');
      }
      // Never cut: it leaves while the note is still taller than the letters.
      for (var at = 1600.0; at < 2000; at += 5) {
        final now = word(at);
        if (now == null) continue;
        final top = _height - (2000 - at) / 10;
        expect(now, first);
        expect(now.bottom - now.height * .8, greaterThan(top), reason: '$at');
      }
      expect(word(1990), isNull);
    }
  });

  test('a name that fits is still there when its note is to be played', () {
    var named = 0;
    for (var length = 100; length < 400; length += 7) {
      final notes = [_note(60, 500, length), _note(61, 500, length)];
      for (final palette in [dark, light]) {
        final coming = draw(notes, key: 50, palette: palette).words;
        final now = draw(notes, key: 50, palette: palette, at: 500).words;
        expect(now, hasLength(coming.length), reason: '$length');
        named += now.length;
      }
    }
    expect(named, greaterThan(100));
  });

  test('the tied part of a note keeps the name', () {
    const note = TimedNote(
      pitch: 60,
      startMs: 0,
      durationMs: 2000,
      sustainFromMs: 500,
    );
    expect(draw([note], at: 100).words, hasLength(1));
    expect(draw([note], at: 1000).words, hasLength(1));
  });

  test('a name keeps clear of the edges, and grows with the note', () {
    var last = 0.0;
    for (final key in [19.0, 22.0, 26.0, 30.0, 60.0]) {
      for (final palette in [dark, light]) {
        final word = draw(
          [_note(60, 0)],
          key: key,
          palette: palette,
        ).words.single;
        final half = key * .94 / 2;
        expect(word.left - (centre(60, key) - half), greaterThan(1.9));
        expect(centre(60, key) + half - word.right, greaterThan(1.9));
        expect(word.height, greaterThanOrEqualTo(last));
        last = word.height;
      }
    }
    expect(last, closeTo(11 * 1.1, 1));
  });

  test('an accidental goes under its letter when the note is narrow', () {
    for (final pitch in [61, 68, 70]) {
      final letters = _names[pitch]!.indexOf(RegExp('[♯♭]'));
      final two = draw([_note(pitch, 500)], key: letters * 16).words;
      expect(two, hasLength(2), reason: _names[pitch]);
      expect(two.first.center.dx, closeTo(two.last.center.dx, .1));
      expect(two.last.center.dy, greaterThan(two.first.center.dy + 6));
      expect(draw([_note(pitch, 500)], key: 110).words, hasLength(1));
    }
  });

  test('on the narrow black keys of a phone, every name is read upwards', () {
    for (final key in [19.0, 23.0, 28.0]) {
      for (final palette in [dark, light]) {
        for (final pitch in [61, 68, 70]) {
          final drawn = draw([_note(pitch, 500)], key: key, palette: palette);
          final word = drawn.words.single;
          expect(drawn.turned, 1);
          expect(word.center.dx, closeTo(centre(pitch, key), 2.5));
          expect(word.height, greaterThan(word.width));
          expect(word.bottom, lessThan(_height - 50));
        }
        expect(draw([_note(60, 500)], key: key).turned, 0);
      }
    }
    // Wide enough, or on a larger screen, they are read across.
    expect(draw([_note(61, 500)], key: 30).turned, 0);
    expect(draw([_note(61, 500)], key: 19, compact: false).turned, 0);
  });

  test('a note too short for its name is bare', () {
    expect(draw([_note(60, 500, 60)]).words, isEmpty);
    expect(draw([_note(60, 500, 200)]).words, hasLength(1));
    // Room for one line, not for two.
    expect(draw([_note(61, 500, 130)], key: 33).words, isEmpty);
    expect(draw([_note(61, 500, 300)], key: 33).words, hasLength(2));
  });

  test('in a tight chord, each name is on the part of its note that shows', () {
    // The black key first, then last: it lies over the white one either way.
    for (final notes in [
      [_note(60, 500), _note(61, 500)],
      [_note(61, 500), _note(60, 500)],
    ]) {
      final words = draw(notes, key: 66).words;
      expect(words, hasLength(2));
      final black = centre(61, 66) - 66 * .31;
      expect(words.first.right, lessThan(black));
      expect(words.last.left, greaterThan(black));
    }
  });
}
