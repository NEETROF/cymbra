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
import 'dart:ui' show Canvas, Color, Offset, Rect;

import '../src/rust/api/musicxml.dart' show OnsetColumn;
import 'beam_groups.dart' show beamCountOf;
import 'smufl.dart';

/// Distance from the last column (the end of the bar) to the closing bar line,
/// in staff spaces.
const double kPartitionRightInset = 1.4;

/// Shares [total] out in proportion to [weights], except that no part gets less
/// than its entry in [minimums]. When the minimums do not fit, they are all
/// reduced by the same factor.
List<double> shareAbove(
  List<double> minimums,
  List<double> weights,
  double total,
) {
  final needed = minimums.fold(0.0, (a, b) => a + b);
  if (needed >= total) {
    final squeeze = needed > 0 ? math.max(0.0, total) / needed : 0.0;
    return [for (final m in minimums) m * squeeze];
  }
  final parts = [...minimums];
  var free = [
    for (var i = 0; i < weights.length; i++)
      if (weights[i] > 0) i,
  ];
  while (free.isNotEmpty) {
    var room = total;
    var weight = 0.0;
    for (var i = 0; i < parts.length; i++) {
      if (free.contains(i)) {
        weight += weights[i];
      } else {
        room -= minimums[i];
      }
    }
    final unit = room / weight;
    final kept = [
      for (final i in free)
        if (unit * weights[i] >= minimums[i]) i,
    ];
    if (kept.length == free.length) {
      for (final i in free) {
        parts[i] = unit * weights[i];
      }
      break;
    }
    free = kept;
  }
  return parts;
}

/// Room a bar needs for its [columns], bar line to bar line, in staff spaces.
double tightestBarWidth(List<OnsetColumn> columns) =>
    columns.isEmpty ? 0 : columns.last.minX + kPartitionRightInset;

/// Horizontal position of every moment of one engraved bar. Notes, directions
/// and the playhead of both staves all read it, so they line up.
class BarColumns {
  BarColumns._(this._positions, this._xs);

  /// Spreads [columns] over a bar [width] wide that starts at [left] and lasts
  /// [length] divisions. Time is proportional to distance wherever the symbols
  /// leave room for it.
  factory BarColumns({
    required List<OnsetColumn> columns,
    required int length,
    required double left,
    required double width,
    required double staffSpace,
  }) {
    final all = columns.length < 2
        ? [
            const OnsetColumn(positionDivisions: 0, minX: 1),
            OnsetColumn(positionDivisions: length, minX: 1),
          ]
        : columns;
    final squeeze = math.min(
      1.0,
      width / ((all.last.minX + kPartitionRightInset) * staffSpace),
    );
    final unit = staffSpace * math.max(0.0, squeeze);
    final gaps = shareAbove(
      [
        for (var i = 1; i < all.length; i++)
          (all[i].minX - all[i - 1].minX) * unit,
      ],
      [
        for (var i = 1; i < all.length; i++)
          (all[i].positionDivisions - all[i - 1].positionDivisions).toDouble(),
      ],
      width - (all.first.minX + kPartitionRightInset) * unit,
    );
    var x = left + all.first.minX * unit;
    return BarColumns._(
      [for (final c in all) c.positionDivisions],
      [x, for (final gap in gaps) x += gap],
    );
  }

  final List<int> _positions;
  final List<double> _xs;

  double xAt(num position) {
    if (position <= _positions.first) return _xs.first;
    for (var i = 1; i < _positions.length; i++) {
      if (position > _positions[i]) continue;
      final from = _positions[i - 1];
      final fraction = (position - from) / (_positions[i] - from);
      return _xs[i - 1] + fraction * (_xs[i] - _xs[i - 1]);
    }
    return _xs.last;
  }
}

/// Where a rest goes on a staff that voices share.
enum RestSide { above, middle, below }

/// The sign of a rest: from its written type, else from its written length in
/// [quarters]. One that [fillsMeasure] is a whole rest in any metre.
String restGlyphOf(
  String? noteType, {
  double? quarters,
  bool fillsMeasure = false,
}) => switch (noteType) {
  null when fillsMeasure => Smufl.restWhole,
  'whole' => Smufl.restWhole,
  'half' => Smufl.restHalf,
  'quarter' => Smufl.restQuarter,
  _ => switch (beamCountOf(noteType, quarters: quarters)) {
    > 0 && final flags => Smufl.shortRest(flags),
    _ when noteType != null || quarters == null => Smufl.restQuarter,
    _ when quarters >= 3.5 => Smufl.restWhole,
    _ when quarters >= 1.5 => Smufl.restHalf,
    _ => Smufl.restQuarter,
  },
};

/// Ink of a rest glyph around its origin, in staff spaces.
({double top, double bottom, double halfWidth}) restExtent(String glyph) =>
    switch (glyph) {
      Smufl.restWhole => (top: 0.04, bottom: 0.54, halfWidth: 0.57),
      Smufl.restHalf => (top: 0.57, bottom: 0.01, halfWidth: 0.57),
      Smufl.rest8th => (top: 0.7, bottom: 1.01, halfWidth: 0.5),
      Smufl.rest16th => (top: 0.72, bottom: 2.0, halfWidth: 0.64),
      Smufl.rest32nd => (top: 1.7, bottom: 2.0, halfWidth: 0.73),
      Smufl.rest64th => (top: 1.72, bottom: 3.01, halfWidth: 0.85),
      Smufl.rest128th => (top: 2.76, bottom: 3.0, halfWidth: 0.97),
      _ => (top: 1.5, bottom: 1.5, halfWidth: 0.54),
    };

/// Where a rest stands from the middle line, in staff spaces (negative = up):
/// the whole rest hangs from the fourth line.
double restStand(String glyph) => glyph == Smufl.restWhole ? -1 : 0;

/// Ink of the rest [glyph] drawn at [origin], with its [dots].
Rect restInk(String glyph, Offset origin, double staffSpace, {int dots = 0}) {
  final (:top, :bottom, :halfWidth) = restExtent(glyph);
  final sign = Rect.fromLTRB(
    origin.dx - halfWidth * staffSpace,
    origin.dy - top * staffSpace,
    origin.dx + halfWidth * staffSpace,
    origin.dy + bottom * staffSpace,
  );
  return dots == 0
      ? sign
      : sign.expandToInclude(
          Rect.fromCircle(
            center: _restDot(glyph, origin, staffSpace, dots - 1),
            radius: 0.2 * staffSpace,
          ),
        );
}

/// Middle of the dot [i] of the rest [glyph] drawn at [origin]: past the sign,
/// in the space a whole rest hangs into, or above the line of any other.
Offset _restDot(String glyph, Offset origin, double staffSpace, int i) =>
    origin.translate(
      // No sign is narrower than a head there.
      (math.max(Smufl.noteheadWidth / 2, restExtent(glyph).halfWidth) +
              0.5 +
              i * 0.5) *
          staffSpace,
      (glyph == Smufl.restWhole ? 0.5 : -0.5) * staffSpace,
    );

/// Draws the [dots] of the rest [glyph] drawn at [origin], and returns where a
/// press names them; null without a dot.
Rect? drawRestDots(
  Canvas canvas,
  String glyph,
  Offset origin,
  double staffSpace,
  int dots,
  Color color,
) {
  if (dots == 0) return null;
  for (var i = 0; i < dots; i++) {
    final at = _restDot(glyph, origin, staffSpace, i);
    Smufl.draw(
      canvas,
      Smufl.augmentationDot,
      at.dx,
      at.dy,
      staffSpace,
      color,
      centerX: true,
    );
  }
  final first = _restDot(glyph, origin, staffSpace, 0);
  return Rect.fromLTWH(
    first.dx - 0.5 * staffSpace,
    first.dy - 0.6 * staffSpace,
    (0.4 + dots * 0.5) * staffSpace,
    1.2 * staffSpace,
  );
}

/// Where a press names the rest [glyph] drawn at [origin]: its ink, and never
/// less than a finger needs.
Rect restPressZone(String glyph, Offset origin, double staffSpace) =>
    restInk(glyph, origin, staffSpace)
        .inflate(staffSpace * 0.1)
        .expandToInclude(
          Rect.fromCenter(
            center: origin.translate(0, -staffSpace * 0.5),
            width: staffSpace * 1.6,
            height: staffSpace * 2.4,
          ),
        );

/// How far a rest moves from the middle of the staff, in whole staff spaces
/// (negative = up), to stay clear of what is [occupied]. [glyph] is its ink in
/// the middle position. It goes to its own [side] unless the other one is much
/// closer. Where nothing is free, it takes the place that hides the least.
int clearRestOffset({
  required Rect glyph,
  required RestSide side,
  required List<Rect> occupied,
  required double staffSpace,
}) {
  const farthest = 6;
  const wrongSide = 3;
  final own = side == RestSide.above ? -1 : 1;
  final candidates = <({int offset, int cost})>[
    if (side == RestSide.middle) (offset: 0, cost: 0),
    for (var i = 1; i <= farthest; i++) ...[
      (offset: own * i, cost: i),
      (offset: -own * i, cost: side == RestSide.middle ? i : i + wrongSide),
    ],
  ]..sort((a, b) => a.cost.compareTo(b.cost));
  final ink = glyph.inflate(staffSpace * 0.15);
  var best = side == RestSide.middle ? 0 : own;
  var least = double.infinity;
  for (final c in candidates) {
    final moved = ink.translate(0, c.offset * staffSpace);
    var covered = 0.0;
    for (final o in occupied) {
      if (!moved.overlaps(o)) continue;
      final shared = moved.intersect(o);
      covered += shared.width * shared.height;
    }
    if (covered == 0) return c.offset;
    if (covered < least) {
      least = covered;
      best = c.offset;
    }
  }
  return best;
}

/// How much two facing stems, whose tips are [missing] too close, each give up:
/// half each, or more from one when the other may not go past its limit. Null
/// when the limits do not leave enough.
(double, double)? shareShortening(
  double missing,
  double firstLimit,
  double secondLimit,
) {
  if (missing > firstLimit + secondLimit) return null;
  final first = math.min(
    firstLimit,
    math.max(missing / 2, missing - secondLimit),
  );
  return (first, missing - first);
}
