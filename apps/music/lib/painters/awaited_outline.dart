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

/// How far the outline goes above and below the heads, in staff spaces.
const double _along = 1.45;

/// The same with half its line, and a hair: the room it needs on the sheet.
const double awaitedReach = _along + .2;

/// A head of the chord a hand strikes now: whether an accidental stands before
/// it, and whether its key is already held.
typedef StruckHead = ({Offset centre, bool altered, bool held});

/// Outline around the heads of a hand still to strike: wide enough to leave them
/// readable, whatever the size of the chord. It tightens round those left as keys
/// are held, widens with heads that stand on both sides of their stem, and passes
/// between the heads and their accidentals. Null when nothing is left to strike.
RRect? awaitedOutline(Iterable<StruckHead> chord, double staffSpace) {
  final left = [
    for (final h in chord)
      if (!h.held) h.centre,
  ];
  if (left.isEmpty) return null;
  const right = 1.6;
  final leftwards = chord.any((h) => h.altered) ? 1.085 : right;
  final xs = left.map((c) => c.dx);
  final ys = left.map((c) => c.dy);
  final rect = Rect.fromLTRB(
    xs.reduce(math.min) - leftwards * staffSpace,
    ys.reduce(math.min) - _along * staffSpace,
    xs.reduce(math.max) + right * staffSpace,
    ys.reduce(math.max) + _along * staffSpace,
  );
  return RRect.fromRectAndRadius(
    rect,
    Radius.circular(math.min(_along * staffSpace, rect.width / 2)),
  );
}

/// Width of the line of the outline: it follows the staff, and is never less than
/// one logical pixel.
double awaitedStroke(double staffSpace) => math.max(1, staffSpace * 3 / 16);

/// The chords struck now, by staff: one outline for each hand.
class StruckChords {
  final Map<int, List<StruckHead>> _byStaff = {};

  void add(
    int staff,
    Offset centre, {
    required bool altered,
    required bool held,
  }) => (_byStaff[staff] ??= []).add((
    centre: centre,
    altered: altered,
    held: held,
  ));

  void paint(Canvas canvas, double staffSpace, Color color) {
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = awaitedStroke(staffSpace)
      ..color = color;
    for (final chord in _byStaff.values) {
      if (awaitedOutline(chord, staffSpace) case final outline?) {
        canvas.drawRRect(outline, stroke);
      }
    }
  }
}
