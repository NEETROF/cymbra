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

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../state/note_label.dart';
import '../theme/cymbra_type.dart';

/// A key to show on the keyboard, with its name, white unless [nameColor] says
/// otherwise.
typedef ShownKey = ({int pitch, Color color, String name, Color? nameColor});

/// A few keys of the piano: the octaves of the notes a mistake is about, or the
/// seven white keys around those of an ornament.
///
/// Drawings: `Refonte-revoir-manquee-*`, `Refonte-revoir-fausse-*`,
/// `Refonte-ornement-signe-*`.
class MiniKeyboardPainter extends CustomPainter {
  MiniKeyboardPainter({required this.keys, required this.textSize})
    : _whitePitches = _octaves(keys),
      _shape = const (
        frame: (12, 8),
        white: (8, 5),
        black: (5, 3),
        blackHeight: .58,
        blackWidth: .58,
        blackName: .72,
        nameAir: 6,
      );

  MiniKeyboardPainter.around({required this.keys, required this.textSize})
    : _whitePitches = _sevenAround(keys),
      _shape = const (
        frame: (14, 10),
        white: (9, 6),
        black: (6, 4),
        blackHeight: .6,
        blackWidth: .6,
        blackName: .8,
        nameAir: 9,
      );

  final List<ShownKey> keys;
  final double textSize;
  final List<int> _whitePitches;

  /// Radii on a large screen then on a phone, and sizes as shares of a key.
  final ({
    (double, double) frame,
    (double, double) white,
    (double, double) black,
    double blackHeight,
    double blackWidth,
    double blackName,
    double nameAir,
  })
  _shape;

  static bool _isWhite(int pitch) =>
      const [0, 2, 4, 5, 7, 9, 11].contains(pitch % 12);

  static List<int> _octaves(List<ShownKey> keys) {
    final octaves = [for (final k in keys) k.pitch ~/ 12]..sort();
    // Three octaves at most: beyond, the names would not fit.
    final (first, last) = octaves.isEmpty
        ? (5, 5)
        : (octaves.first, octaves.last.clamp(octaves.first, octaves.first + 2));
    return [
      for (var p = first * 12; p < (last + 1) * 12; p++)
        if (_isWhite(p)) p,
    ];
  }

  /// From C to B when the keys are in one octave, otherwise with the keys in the
  /// middle.
  static List<int> _sevenAround(List<ShownKey> keys) {
    final pitches = [for (final k in keys) k.pitch]..sort();
    var first = pitches.first ~/ 12 * 12;
    if (pitches.last >= first + 12) {
      first = pitches.first;
      for (var left = 2; left > 0 || !_isWhite(first); first--) {
        if (_isWhite(first)) left--;
      }
    }
    return [
      for (var p = first; p < first + 12; p++)
        if (_isWhite(p)) p,
    ];
  }

  int get whiteCount => _whitePitches.length;

  /// Whether every one of [pitches] is among the keys drawn.
  @visibleForTesting
  bool shows(Iterable<int> pitches) =>
      pitches.every((p) => p >= _whitePitches.first && p <= _whitePitches.last);

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / whiteCount;
    final compact = size.height < 80;
    Radius radius((double, double) of) =>
        Radius.circular(compact ? of.$2 : of.$1);
    final frame = RRect.fromRectAndRadius(
      Offset.zero & size,
      radius(_shape.frame),
    );
    canvas
      ..clipRRect(frame)
      ..drawRRect(frame, Paint()..color = const Color(0xFF1A151F));
    ShownKey? shown(int pitch) {
      for (final key in keys) {
        if (key.pitch == pitch) return key;
      }
      return null;
    }

    void name(ShownKey key, Offset bottom, double size) {
      final text = TextPainter(
        text: TextSpan(
          text: inTextFont(key.name),
          style: TextStyle(
            fontFamily: kTextFamily,
            fontSize: size,
            height: 1,
            fontWeight: FontWeight.w700,
            fontVariations: const [FontVariation.weight(700)],
            color: key.nameColor ?? const Color(0xFFFFFFFF),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas, bottom - Offset(text.width / 2, text.height));
    }

    for (final (i, pitch) in _whitePitches.indexed) {
      final key = shown(pitch);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(i * unit + 1, -8, unit - 2, size.height + 6),
          radius(_shape.white),
        ),
        Paint()..color = key?.color ?? const Color(0xFFFBF7EC),
      );
      if (key != null) {
        name(
          key,
          Offset((i + .5) * unit, size.height - (compact ? 7 : 10)),
          textSize,
        );
      }
    }
    for (final (i, white) in _whitePitches.indexed) {
      // No black key after E and B, nor past the last one.
      if (_isWhite(white + 1) || i == whiteCount - 1) continue;
      final key = shown(white + 1);
      final height = size.height * _shape.blackHeight;
      final width = unit * _shape.blackWidth;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH((i + 1) * unit - width / 2, -8, width, height + 8),
          radius(_shape.black),
        ),
        Paint()..color = key?.color ?? const Color(0xFF1B1621),
      );
      if (key != null) {
        name(
          key,
          Offset((i + 1) * unit, height - _shape.nameAir),
          textSize * _shape.blackName,
        );
      }
    }
  }

  @override
  bool shouldRepaint(MiniKeyboardPainter old) =>
      !listEquals(old.keys, keys) || old.textSize != textSize;
}
