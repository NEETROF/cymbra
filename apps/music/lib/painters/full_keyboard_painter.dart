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

/// The 88 keys, with those held and those just played (`k88` in
/// `design/music/generator/new.mjs`). The lacquer and the felt are the same in
/// both themes.
class FullKeyboardPainter extends CustomPainter {
  const FullKeyboardPainter({
    required this.held,
    required this.recent,
    required this.labels,
    required this.labelStyle,
    required this.compact,
  });

  /// Pitches of the keys held down.
  final Set<int> held;

  /// Pitches played just before, shown pale.
  final Set<int> recent;

  /// What is written on each C, by pitch.
  final Map<int, String> labels;
  final TextStyle labelStyle;
  final bool compact;

  static const _first = 21;
  static const _last = 108;
  static const _whites = 52;
  static const _lacquer = Color(0xFF15101C);
  static const _felt = Color(0xFF7A2333);
  static const _white = Color(0xFFF1EADB);
  static const _black = Color(0xFF1E1826);
  static const _lit = Color(0xFF5C9DFF);
  static const _pale = Color(0xFFBCD6FF);
  static const _ink = Color(0xFF5B5262);

  static bool _isBlack(int pitch) =>
      const {1, 3, 6, 8, 10}.contains(pitch % 12);

  @override
  void paint(Canvas canvas, Size size) {
    final top = compact ? 5.0 : 8.0;
    final key = size.width / _whites;
    canvas
      ..drawRect(Offset.zero & size, Paint()..color = _lacquer)
      ..drawRect(Rect.fromLTWH(0, 0, size.width, top), Paint()..color = _felt);
    final blacks = <(double, int)>[];
    var x = 0.0;
    for (var pitch = _first; pitch <= _last; pitch++) {
      if (_isBlack(pitch)) {
        blacks.add((x, pitch));
        continue;
      }
      canvas.drawRect(
        Rect.fromLTRB(x + .6, top, x + key - .6, size.height),
        Paint()
          ..color = held.contains(pitch)
              ? _lit
              : recent.contains(pitch)
              ? _pale
              : _white,
      );
      if (labels[pitch] case final label?) {
        final text = TextPainter(
          text: TextSpan(
            text: label,
            style: labelStyle.copyWith(
              color: held.contains(pitch) ? _black : _ink,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        text.paint(
          canvas,
          Offset(
            x + (key - text.width) / 2,
            size.height - text.height - (compact ? 2 : 8),
          ),
        );
        text.dispose();
      }
      x += key;
    }
    for (final (center, pitch) in blacks) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            center - key * .31,
            top,
            key * .62,
            (size.height - top) * .62,
          ),
          const Radius.circular(2),
        ),
        Paint()
          ..color = held.contains(pitch)
              ? _lit
              : recent.contains(pitch)
              ? _pale
              : _black,
      );
    }
  }

  @override
  bool shouldRepaint(FullKeyboardPainter old) =>
      old.held != held ||
      old.recent != recent ||
      old.labels != labels ||
      old.labelStyle != labelStyle ||
      old.compact != compact;
}
