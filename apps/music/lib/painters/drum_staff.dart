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

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'label_cache.dart';
import 'notation_palette.dart';

/// A piece of the kit written beside the staff, at the height of its notes.
typedef DrumStaffName = ({String label, int diatonic, bool foot});

/// What the drum notation shows besides the notes: the names of the pieces at
/// the head of the staff, and the beats counted under it.
///
/// Drawings: `Refonte-batterie-portee-*`, `Refonte-batterie-partition-*`.
@immutable
class DrumStaff {
  const DrumStaff({
    required this.names,
    required this.and,
    this.beatMs = 500,
    this.compact = false,
  });

  final List<DrumStaffName> names;

  /// The word counted between two beats ("1 et 2 et").
  final String and;

  /// Length of a beat of the piece, which sizes the scrolling staff.
  final double beatMs;

  /// On a phone.
  final bool compact;

  /// Beats ahead of the playhead on the scrolling staff, as drawn.
  double get beatsAhead => compact ? 7 : 5.5;

  double get nameSize => compact ? 12 : 16;

  /// Room taken by the widest of the names, in the hand and foot colours.
  double widthOf(NotationPalette palette, double size) => names.fold(
    0,
    (w, n) => math.max(
      w,
      cachedLabel(n.label, palette.words, size, _ink(n, palette)).width,
    ),
  );

  static Color _ink(DrumStaffName name, NotationPalette palette) =>
      name.foot ? palette.handLeft : palette.handRight;

  /// Writes the names between [left] and [right], each at the height [yOf]
  /// gives its notes. Two pieces written too close to be read one under the
  /// other move apart.
  void paintNames(
    Canvas canvas,
    NotationPalette palette, {
    required double Function(int diatonic) yOf,
    required double left,
    required double size,
    double? right,
  }) {
    final sorted = [...names]..sort((a, b) => b.diatonic - a.diatonic);
    final heights = placeNames(
      [for (final name in sorted) yOf(name.diatonic)],
      size * 1.2,
      staffSpace: 2 * (yOf(0) - yOf(1)),
    );
    for (final (i, name) in sorted.indexed) {
      final text = cachedLabel(
        name.label,
        palette.words,
        size,
        _ink(name, palette),
      );
      text.paint(
        canvas,
        Offset(
          right == null ? left : right - text.width,
          heights[i] - text.height / 2,
        ),
      );
    }
  }

  /// Where the names of the increasing [heights] are written. There is room
  /// above the staff: the first name leaves the others at their notes and goes
  /// up by a little more than a [staffSpace].
  @visibleForTesting
  static List<double> placeNames(
    List<double> heights,
    double gap, {
    required double staffSpace,
  }) {
    if (heights.length < 2) return heights;
    final others = spread(heights.sublist(1), gap);
    final free = others.first - heights.first >= gap;
    return [
      free ? heights.first : others.first - math.max(gap, 1.05 * staffSpace),
      ...others,
    ];
  }

  /// Moves the increasing [heights] apart until they are [gap] from each other,
  /// each crowd staying around its middle.
  @visibleForTesting
  static List<double> spread(List<double> heights, double gap) {
    final crowds = <({double middle, int count})>[];
    for (final y in heights) {
      var crowd = (middle: y, count: 1);
      while (crowds.isNotEmpty &&
          crowd.middle - crowds.last.middle <
              gap * (crowd.count + crowds.last.count) / 2) {
        final above = crowds.removeLast();
        final count = above.count + crowd.count;
        crowd = (
          middle:
              (above.middle * above.count + crowd.middle * crowd.count) / count,
          count: count,
        );
      }
      crowds.add(crowd);
    }
    return [
      for (final crowd in crowds)
        for (var i = 0; i < crowd.count; i++)
          crowd.middle + (i - (crowd.count - 1) / 2) * gap,
    ];
  }

  /// Counts the beats of one measure on [baseline]. [xAt] places a share of
  /// the measure; [now] is the share being played, or null.
  void paintCount(
    Canvas canvas,
    NotationPalette palette, {
    required int beats,
    required int beatType,
    required double baseline,
    required double Function(double share) xAt,
    required bool page,
    double? now,
  }) {
    if (beats < 1) return;
    // Only a beat worth a quarter note or more is divided in two.
    final parts = beatType <= 4 ? 2 : 1;
    final steps = beats * parts;
    final current = now == null ? null : (now * steps + 1e-6).floor();
    final soft = palette.words.copyWith(fontWeight: FontWeight.w500);
    for (var i = 0; i < steps; i++) {
      final beat = i % parts == 0;
      final size = page
          ? (beat ? 16.0 : 13.0)
          : compact
          ? (beat ? 14.0 : 12.0)
          : (beat ? 22.0 : 16.0);
      final text = cachedLabel(
        beat ? '${i ~/ parts + 1}' : and,
        beat ? palette.words : soft,
        size,
        i == current ? palette.accent : palette.number,
      );
      final x = xAt(i / steps);
      text.paint(
        canvas,
        Offset(
          x - text.width / 2,
          baseline -
              text.computeDistanceToActualBaseline(TextBaseline.alphabetic),
        ),
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      other is DrumStaff &&
      listEquals(other.names, names) &&
      other.and == and &&
      other.beatMs == beatMs &&
      other.compact == compact;

  @override
  int get hashCode => Object.hash(Object.hashAll(names), and, beatMs, compact);
}
