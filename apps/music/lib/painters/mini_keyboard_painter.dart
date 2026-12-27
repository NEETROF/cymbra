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

import '../theme/cymbra_type.dart';

/// A key to show on the keyboard, with its name.
typedef ShownKey = ({int pitch, Color color, String name});

/// A few keys of the piano, with the notes a mistake is about.
///
/// Drawings: `Refonte-revoir-manquee-*`, `Refonte-revoir-fausse-*`.
class MiniKeyboardPainter extends CustomPainter {
  MiniKeyboardPainter({required this.keys, required this.textSize})
    : _first = _octave(keys, last: false),
      _last = _octave(keys, last: true);

  final List<ShownKey> keys;
  final double textSize;
  final int _first;
  final int _last;

  static const _whites = [0, 2, 4, 5, 7, 9, 11];

  static int _octave(List<ShownKey> keys, {required bool last}) {
    final octaves = [for (final k in keys) k.pitch ~/ 12]..sort();
    if (octaves.isEmpty) return 5;
    // Three octaves at most: beyond, the names would not fit.
    return last
        ? octaves.last.clamp(octaves.first, octaves.first + 2)
        : octaves.first;
  }

  int get whiteCount => (_last - _first + 1) * 7;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / whiteCount;
    final compact = size.height < 80;
    final frame = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(compact ? 8 : 12),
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
          text: key.name,
          style: TextStyle(
            fontFamily: kTextFamily,
            fontSize: size,
            height: 1,
            fontWeight: FontWeight.w700,
            fontVariations: const [FontVariation.weight(700)],
            color: const Color(0xFFFFFFFF),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas, bottom - Offset(text.width / 2, text.height));
    }

    final radius = Radius.circular(compact ? 5 : 8);
    for (var i = 0; i < whiteCount; i++) {
      final key = shown((_first + i ~/ 7) * 12 + _whites[i % 7]);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(i * unit + 1, -8, unit - 2, size.height + 6),
          radius,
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
    for (var i = 0; i < whiteCount; i++) {
      // No black key after E and B.
      if (i % 7 == 2 || i % 7 == 6) continue;
      final key = shown((_first + i ~/ 7) * 12 + _whites[i % 7] + 1);
      final height = size.height * .58;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            (i + 1) * unit - unit * .29,
            -8,
            unit * .58,
            height + 8,
          ),
          Radius.circular(compact ? 3 : 5),
        ),
        Paint()..color = key?.color ?? const Color(0xFF1B1621),
      );
      if (key != null) {
        name(key, Offset((i + 1) * unit, height - 6), textSize * .72);
      }
    }
  }

  @override
  bool shouldRepaint(MiniKeyboardPainter old) =>
      old.keys != keys || old.textSize != textSize;
}
