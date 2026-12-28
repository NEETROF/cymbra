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

import '../state/note_label.dart' show NoteFigure;
import 'smufl.dart';

/// Notes side by side, without a staff: only how long they last matters.
///
/// Drawings: `Refonte-lecon-question-*`.
class FiguresPainter extends CustomPainter {
  const FiguresPainter({required this.figures, required this.compact});

  /// Each note, and its ink.
  final List<(NoteFigure, Color)> figures;
  final bool compact;

  @override
  void paint(Canvas canvas, Size size) {
    if (figures.isEmpty) return;
    // A note with its stem is four spaces high.
    final space = math.min(compact ? 21.0 : 44.0, size.height / 4.6);
    final step = math.min(compact ? 140.0 : 260.0, size.width / figures.length);
    final first = (size.width - step * (figures.length - 1)) / 2;
    for (final (i, (figure, ink)) in figures.indexed) {
      Smufl.draw(
        canvas,
        switch (figure) {
          NoteFigure.whole => Smufl.noteWhole,
          NoteFigure.half => Smufl.noteHalfUp,
          NoteFigure.eighth => Smufl.note8thUp,
          NoteFigure.sixteenth => Smufl.note16thUp,
          _ => Smufl.noteQuarterUp,
        },
        first + i * step,
        size.height / 2 + 1.5 * space,
        space,
        ink,
        centerX: true,
      );
    }
  }

  @override
  bool shouldRepaint(FiguresPainter old) =>
      old.compact != compact || !_same(old.figures);

  bool _same(List<(NoteFigure, Color)> others) =>
      others.length == figures.length &&
      figures.indexed.every((note) => others[note.$1] == note.$2);
}
