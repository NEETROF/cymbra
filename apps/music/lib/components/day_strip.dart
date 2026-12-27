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
import 'package:flutter/rendering.dart' show OverflowBoxFit;

import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';

enum StripDayState { played, missed, idle }

/// One day of a [DayStrip].
@immutable
class StripDay {
  const StripDay({
    required this.letter,
    required this.semanticLabel,
    this.state = StripDayState.idle,
    this.isToday = false,
    this.caption,
  });

  /// The initial of the day.
  final String letter;

  /// The whole day, and whether it was played.
  final String semanticLabel;
  final StripDayState state;
  final bool isToday;

  /// A word under the square, such as "today".
  final String? caption;
}

/// Some days side by side: played, missed, or nothing.
///
/// Drawings: `Refonte-serie-en-cours-*`, `Refonte-serie-a-reprendre-*`.
class DayStrip extends StatelessWidget {
  const DayStrip({super.key, required this.days});

  final List<StripDay> days;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: context.metrics.compact ? 8 : 10,
    children: [for (final day in days) Expanded(child: _Day(day))],
  );
}

class _Day extends StatelessWidget {
  const _Day(this.day);
  final StripDay day;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final radius = compact ? 10.0 : 14.0;
    final played = day.state == StripDayState.played;
    final missed = day.state == StripDayState.missed;
    return Semantics(
      container: true,
      label: day.semanticLabel,
      child: ExcludeSemantics(
        child: Column(
          spacing: compact ? 4 : 6,
          children: [
            SizedBox(
              height: compact ? 46 : 60,
              width: double.infinity,
              child: CustomPaint(
                foregroundPainter: _DayOutline(
                  radius: radius,
                  dashed: missed ? tokens.mutedText : null,
                  ring: day.isToday ? tokens.text : null,
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: played
                        ? tokens.accent
                        : missed
                        ? null
                        : tokens.raised,
                    borderRadius: BorderRadius.circular(radius),
                  ),
                  child: Center(
                    child: Text(
                      day.letter,
                      style: context.type.text(
                        compact ? TextSize.s16 : TextSize.s20,
                        weight: FontWeight.w700,
                        color: played ? tokens.onAccent : tokens.mutedText,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (day.caption case final caption?)
              // Longer than its square in some languages.
              OverflowBox(
                maxWidth: 120,
                fit: OverflowBoxFit.deferToChild,
                child: Text(
                  caption,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  softWrap: false,
                  style: context.type.muted(
                    compact ? TextSize.s12 : TextSize.s14,
                    height: 1.3,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The dashes of a missed day, and the ring around today, just outside of it.
class _DayOutline extends CustomPainter {
  const _DayOutline({required this.radius, this.dashed, this.ring});

  final double radius;
  final Color? dashed;
  final Color? ring;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (ring case final ring?) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect.inflate(3), Radius.circular(radius + 3)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = ring,
      );
    }
    if (dashed case final dashed?) {
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = dashed;
      final path = Path()
        ..addRRect(
          RRect.fromRectAndRadius(rect.deflate(1), Radius.circular(radius - 1)),
        );
      for (final metric in path.computeMetrics()) {
        for (var at = 0.0; at < metric.length; at += 10) {
          canvas.drawPath(
            metric.extractPath(at, math.min(at + 6, metric.length)),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_DayOutline old) =>
      old.radius != radius || old.dashed != dashed || old.ring != ring;
}
