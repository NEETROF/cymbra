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

import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';

/// The scores of a piece try after try, between the two steps to reach.
///
/// Drawings: `Refonte-scores-*`, `Refonte-batterie-scores-*`,
/// `Refonte-catalogue-scores-*`.
class ScoreCurve extends StatelessWidget {
  const ScoreCurve({
    super.key,
    required this.scores,
    required this.steps,
    required this.stepLabel,
    this.label,
    this.last,
    required this.semanticLabel,
  });

  /// From 0 to 100, oldest first.
  final List<int> scores;

  /// The scores that count, from 0 to 100.
  final List<int> steps;
  final String Function(int step) stepLabel;

  /// What the points are; with [last], under the curve.
  final String? label;

  /// When the last one was.
  final String? last;

  /// Says every score in words.
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final tokens = context.tokens;
    final style = context.type.muted(compact ? TextSize.s12 : TextSize.s14);
    final axis = compact ? 34.0 : 40.0;
    return Semantics(
      label: semanticLabel,
      container: true,
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: CustomPaint(
                painter: _CurvePainter(
                  scores: scores,
                  steps: [for (final s in steps) (at: s, name: stepLabel(s))],
                  axis: axis,
                  line: tokens.line,
                  curve: tokens.accent,
                  behind: tokens.surface,
                  labels: context.type.muted(
                    compact ? TextSize.s12 : TextSize.s13,
                    weight: FontWeight.w600,
                  ),
                  scaler: MediaQuery.textScalerOf(context),
                ),
              ),
            ),
            if (label != null || last != null)
              Padding(
                padding: EdgeInsets.only(left: axis),
                child: Row(
                  spacing: Gaps.sm,
                  children: [
                    Expanded(child: Text(label ?? '', style: style)),
                    if (last case final last?) Text(last, style: style),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CurvePainter extends CustomPainter {
  const _CurvePainter({
    required this.scores,
    required this.steps,
    required this.axis,
    required this.line,
    required this.curve,
    required this.behind,
    required this.labels,
    required this.scaler,
  });

  final List<int> scores;
  final List<({int at, String name})> steps;

  /// The room of the names of the steps, on the left.
  final double axis;
  final Color line;
  final Color curve;
  final Color behind;
  final TextStyle labels;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    final lowest = [30, for (final s in scores) s - 8].reduce(math.min);
    double y(int score) =>
        10 + (size.height - 20) * (100 - score) / (100 - lowest);
    double x(int i) => scores.length < 2
        ? axis + (size.width - axis) / 2
        : axis + 8 + i * (size.width - axis - 20) / (scores.length - 1);

    final grid = Paint()
      ..color = line
      ..strokeWidth = 1.5;
    for (final (:at, :name) in steps) {
      canvas.drawLine(Offset(axis, y(at)), Offset(size.width, y(at)), grid);
      final text = TextPainter(
        text: TextSpan(text: name, style: labels),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      // Kept off the lines, however large the text.
      final fit = math.min(1.0, (axis - 4) / text.width);
      canvas
        ..save()
        ..translate(0, y(at) - text.height * fit / 2)
        ..scale(fit);
      text.paint(canvas, Offset.zero);
      canvas.restore();
      text.dispose();
    }
    if (scores.isEmpty) return;

    final points = [for (final (i, s) in scores.indexed) Offset(x(i), y(s))];
    canvas.drawPath(
      Path()..addPolygon(points, false),
      Paint()
        ..color = curve
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    final best = scores.indexOf(scores.reduce(math.max));
    for (final (i, point) in points.indexed) {
      final radius = i == best ? 7.0 : 4.0;
      canvas
        ..drawCircle(point, radius + 1, Paint()..color = behind)
        ..drawCircle(point, radius - 1, Paint()..color = curve);
    }
  }

  @override
  bool shouldRepaint(_CurvePainter old) =>
      old.scores != scores ||
      old.steps != steps ||
      old.axis != axis ||
      old.line != line ||
      old.curve != curve ||
      old.behind != behind ||
      old.labels != labels ||
      old.scaler != scaler;
}
