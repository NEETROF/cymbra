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

import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';

/// How far a score goes, with a notch at each step still to reach.
///
/// Without a notch it is Flutter's [LinearProgressIndicator], already styled by
/// the theme: use that for a load or a lesson.
///
/// Drawings: `Refonte-places-*`, `Refonte-accueil-provisoire-*`,
/// `Refonte-etape-*`.
class ScoreBar extends StatelessWidget {
  const ScoreBar({
    super.key,
    required this.value,
    required this.semanticLabel,
    this.steps = const [],
    this.masteredAt = .9,
    this.height,
    this.behind,
    this.before,
    this.color,
    this.flatEnd = false,
  });

  /// From 0 to 1.
  final double value;

  /// Says the score and the steps in words.
  final String semanticLabel;

  /// Positions of the notches, from 0 to 1.
  final List<double> steps;

  /// The bar turns to the success colour from there on.
  final double masteredAt;
  final double? height;

  /// What the bar is on, seen through the notches; a card unless said.
  final Color? behind;

  /// The former score, from 0 to 1, lighter than what was gained since.
  final double? before;

  /// The accent unless said.
  final Color? color;

  /// Whether the fill ends straight even without steps.
  final bool flatEnd;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final height = this.height ?? (context.metrics.compact ? 8.0 : 12.0);
    // A notch shows what is behind the bar.
    final behind = this.behind ?? Theme.of(context).colorScheme.surface;
    return Semantics(
      label: semanticLabel,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(
            painter: _ScoreBarPainter(
              value: value.clamp(0, 1).toDouble(),
              steps: steps,
              // On a raised row, the track would not be seen.
              track: behind == tokens.raised ? tokens.line : tokens.track,
              fill: value >= masteredAt
                  ? tokens.success
                  : (color ?? tokens.accent),
              flatEnd: flatEnd,
              notch: behind,
              before: before,
              direction: Directionality.of(context),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScoreBarPainter extends CustomPainter {
  const _ScoreBarPainter({
    required this.value,
    required this.steps,
    required this.track,
    required this.fill,
    required this.notch,
    required this.before,
    required this.flatEnd,
    required this.direction,
  });

  final double value;
  final List<double> steps;
  final Color track;
  final Color fill;
  final Color notch;
  final double? before;
  final bool flatEnd;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    if (direction == TextDirection.rtl) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    void bar(double left, double width, Color color) => canvas.drawRect(
      Rect.fromLTWH(left, 0, width, size.height),
      Paint()..color = color,
    );
    bar(0, size.width, track);
    if (steps.isEmpty && !flatEnd) {
      // Without steps the fill ends round, as drawn.
      canvas.drawRRect(
        RRect.fromLTRBR(
          0,
          0,
          size.width * value,
          size.height,
          Radius.circular(size.height / 2),
        ),
        Paint()..color = fill,
      );
    } else {
      bar(0, size.width * value, fill);
    }
    if (before case final before?) {
      bar(
        0,
        size.width * before.clamp(0, 1),
        Color.lerp(fill, const Color(0xFFFFFFFF), .5)!,
      );
    }
    for (final step in steps) {
      bar(size.width * step - 1.5, 3, notch);
    }
  }

  @override
  bool shouldRepaint(_ScoreBarPainter old) =>
      old.value != value ||
      old.steps != steps ||
      old.track != track ||
      old.fill != fill ||
      old.notch != notch ||
      old.before != before ||
      old.flatEnd != flatEnd ||
      old.direction != direction;
}
