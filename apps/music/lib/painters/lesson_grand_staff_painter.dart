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

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../courses/lesson_pitch.dart';
import '../theme/cymbra_tokens.dart';
import 'lesson_staff_painter.dart';

/// The two staves of the piano, joined by a line: the right hand above, the left
/// hand below.
///
/// Drawings: `Refonte-test-deux-mains-*`.
class LessonGrandStaffPainter extends CustomPainter {
  LessonGrandStaffPainter({
    required this.tokens,
    required double maxSpace,
    required int slots,
    required Size size,
    required LessonStaffPainter Function(
      LessonClef clef,
      LessonStaffGeometry geometry,
    )
    staffOf,
  }) : _space = math.min(maxSpace, size.height / _spacesHigh) {
    final top = (size.height - 13 * _space) / 2;
    const first = 4.6;
    LessonStaffPainter staff(LessonClef clef, double under) => staffOf(
      clef,
      LessonStaffGeometry(
        space: _space,
        bottom: top + under * _space,
        first: first * _space,
        step: (size.width - (first + 1) * _space) / slots,
      ),
    );
    _treble = staff(LessonClef.treble, 4);
    _bass = staff(LessonClef.bass, 13);
  }

  /// Two staves five spaces apart, and what goes past them.
  static const double _spacesHigh = 16.5;

  final CymbraTokens tokens;
  final double _space;
  late final LessonStaffPainter _treble;
  late final LessonStaffPainter _bass;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawLine(
      Offset(0, _treble.geometry.bottom - 4 * _space),
      Offset(0, _bass.geometry.bottom),
      Paint()
        ..color = tokens.mutedText
        ..strokeWidth = math.max(1.6, _space * .1),
    );
    _treble.paint(canvas, size);
    _bass.paint(canvas, size);
  }

  @override
  bool shouldRepaint(LessonGrandStaffPainter old) =>
      old.tokens != tokens ||
      _treble.shouldRepaint(old._treble) ||
      _bass.shouldRepaint(old._bass);
}
