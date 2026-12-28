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

import 'package:flutter/painting.dart';

import '../state/note_ornament.dart';
import 'smufl.dart';

/// The glyph of an ornament sign.
String ornamentGlyph(OrnamentKind kind) => switch (kind) {
  OrnamentKind.trill => Smufl.ornamentTrill,
  OrnamentKind.mordent => Smufl.ornamentShortTrill,
  OrnamentKind.lowerMordent => Smufl.ornamentMordent,
  OrnamentKind.turn => Smufl.ornamentTurn,
};

/// Height of a sign over its baseline, and the depth of one that has a stroke
/// through it, in staff spaces.
double ornamentHeight(OrnamentKind kind) => switch (kind) {
  OrnamentKind.trill => 1.56,
  OrnamentKind.mordent => .98,
  OrnamentKind.lowerMordent => 1.28,
  OrnamentKind.turn => .87,
};
double _depthOf(OrnamentKind kind) =>
    kind == OrnamentKind.lowerMordent ? .3 : 0;

/// Width of a sign, in staff spaces.
double ornamentWidth(OrnamentKind kind) => switch (kind) {
  OrnamentKind.trill => 2.08,
  OrnamentKind.mordent || OrnamentKind.lowerMordent => 2.92,
  OrnamentKind.turn => 1.84,
};

/// Where a sign centred on [x] leaves ink when it sits on [baseline].
Rect ornamentInk(
  OrnamentKind kind,
  double x,
  double baseline,
  double staffSpace,
) {
  final half = ornamentWidth(kind) * staffSpace / 2;
  return Rect.fromLTRB(
    x - half,
    baseline - ornamentHeight(kind) * staffSpace,
    x + half,
    baseline + _depthOf(kind) * staffSpace,
  );
}

/// A sign stands this far over the stem of its note, over its head when the
/// stem goes down (past the outline of a note to play), and over the staff.
const double _overStem = .85;
const double _overHead = 1.75;
const double _overStaff = .6;

/// Room (staff spaces) a sign needs over the head of its note, up to the edge of
/// the sheet.
double ornamentReach(OrnamentKind kind, {required double? stem}) =>
    math.max(_overHead, (stem ?? 0) + _overStem) + ornamentHeight(kind) + 1;

/// The baseline of the sign of a note, in the ink of its staff: over the note
/// itself, whose highest ink is [noteTop], then over whatever else is there.
double ornamentBaseline(
  OrnamentKind kind, {
  required double x,
  required double headY,
  required double noteTop,
  required double staffTop,
  required Iterable<Rect> around,
  required double staffSpace,
}) {
  var baseline = [
    noteTop - _overStem * staffSpace,
    headY - _overHead * staffSpace,
    staffTop - _overStaff * staffSpace,
  ].reduce(math.min);
  final air = .3 * staffSpace;
  final highestFirst = around.toList()
    ..sort((a, b) => b.bottom.compareTo(a.bottom));
  for (final ink in highestFirst) {
    if (ornamentInk(kind, x, baseline, staffSpace).inflate(air).overlaps(ink)) {
      baseline = ink.top - air - _depthOf(kind) * staffSpace;
    }
  }
  return baseline;
}

void drawOrnament(
  Canvas canvas,
  OrnamentKind kind,
  double x,
  double baseline,
  double staffSpace,
  Color color,
) => Smufl.draw(
  canvas,
  ornamentGlyph(kind),
  x,
  baseline,
  staffSpace,
  color,
  centerX: true,
);
