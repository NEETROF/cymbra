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

import '../painters/celebration_motion.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'practice_ring.dart';

/// How far the goal of the day is: a ring that fills, green once it is full. With a
/// [motion], it closes on the last activity.
///
/// Drawings: `Refonte-seance-*`, `Refonte-seance-faite-mouvement-*`.
class GoalRing extends StatelessWidget {
  const GoalRing({
    super.key,
    required this.done,
    required this.goal,
    this.motion,
  });

  final int done;
  final int goal;

  /// Null when nothing moves.
  final GoalMotion? motion;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final motion = this.motion;
    final size = compact ? 22.0 : 29.0;
    // Green only once it is closed.
    final value = motion == null || motion.isClosed
        ? done / goal
        : math.min((goal - 1 + motion.filled) / goal, .999);
    return CustomPaint(
      painter: switch (motion?.ripple) {
        final share? => _RingRipple(
          share: share,
          radius: size / 2,
          color: context.tokens.success,
        ),
        null => null,
      },
      child: Transform.scale(
        scale: motion?.ringScale ?? 1,
        child: ProgressRing(value: value, size: size, stroke: compact ? 4 : 5),
      ),
    );
  }
}

/// The circle that leaves the ring as it closes.
class _RingRipple extends CustomPainter {
  const _RingRipple({
    required this.share,
    required this.radius,
    required this.color,
  });

  final double share;
  final double radius;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawCircle(
    size.center(Offset.zero),
    radius * (.9 + .45 * Curves.easeOutCubic.transform(share)),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..color = color.withValues(alpha: .7 * (1 - share)),
  );

  @override
  bool shouldRepaint(_RingRipple old) =>
      old.share != share || old.radius != radius || old.color != color;
}

/// The activities of the day, one under the other, and how many of them are done.
///
/// It fills its height with [rows], three as drawn.
///
/// Drawings: `Refonte-seance-*`.
class DayCard extends StatelessWidget {
  const DayCard({
    super.key,
    required this.title,
    required this.done,
    required this.goal,
    required this.count,
    required this.goalLabel,
    required this.onGoal,
    required this.rows,
    this.motion,
  });

  /// Rows the height is made for.
  static const _rows = 3;

  final String title;
  final int done;
  final int goal;

  /// "1 sur 2", and what it says aloud, with what touching it does.
  final String count;
  final String goalLabel;
  final VoidCallback onGoal;
  final List<Widget> rows;

  /// While the goal just reached is celebrated.
  final GoalMotion? motion;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(compact ? 16 : 24),
      ),
      child: Padding(
        padding: EdgeInsets.only(bottom: compact ? 0 : 14),
        child: Column(
          children: [
            Expanded(
              flex: compact ? 42 : 84,
              child: Padding(
                padding: EdgeInsets.only(
                  left: compact ? 14 : 22,
                  right: compact ? 4 : 10,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.type.title(
                            compact ? TitleSize.s16 : TitleSize.s22,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    Semantics(
                      button: true,
                      label: goalLabel,
                      excludeSemantics: true,
                      onTap: onGoal,
                      child: InkWell(
                        key: const Key('session-goal'),
                        onTap: onGoal,
                        customBorder: const StadiumBorder(),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            minHeight: CymbraMetrics.touch,
                          ),
                          child: Padding(
                            padding: EdgeInsets.only(
                              left: 7,
                              right: compact ? 3 : 2,
                            ),
                            child: Row(
                              spacing: compact ? 6 : 9,
                              children: [
                                GoalRing(
                                  done: done,
                                  goal: goal,
                                  motion: motion,
                                ),
                                Text(
                                  count,
                                  style: context.type.text(
                                    compact ? TextSize.s14 : TextSize.s17,
                                    weight: FontWeight.w700,
                                    color:
                                        done >= goal &&
                                            (motion?.isClosed ?? true)
                                        ? tokens.success
                                        : tokens.text,
                                  ),
                                ),
                                Icon(
                                  Icons.tune,
                                  size: compact ? 18 : 20,
                                  color: tokens.mutedText,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            for (var i = 0; i < _rows; i++)
              Expanded(
                flex: compact ? 42 : 76,
                child: i < rows.length ? rows[i] : const SizedBox.expand(),
              ),
          ],
        ),
      ),
    );
  }
}

/// One activity of a [DayCard].
class DayActivityRow extends StatelessWidget {
  const DayActivityRow({
    super.key,
    required this.icon,
    required this.kind,
    required this.title,
    required this.shortTitle,
    required this.label,
    required this.done,
    required this.current,
    required this.onPressed,
  });

  final IconData icon;

  /// What it is, over its [title]. A phone has one line, [shortTitle].
  final String kind;
  final String title;
  final String shortTitle;

  /// All of it, said aloud.
  final String label;
  final bool done;

  /// The one to do now.
  final bool current;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(compact ? 10 : 14),
    );
    final name = Text(
      compact ? shortTitle : title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: context.type.text(
        compact ? TextSize.s14 : TextSize.s17,
        weight: current ? FontWeight.w700 : FontWeight.w600,
        color: done ? tokens.mutedText : tokens.text,
      ),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(
        compact ? 6 : 10,
        0,
        compact ? 6 : 10,
        compact ? 2 : 4,
      ),
      child: Semantics(
        button: true,
        selected: current,
        label: label,
        excludeSemantics: true,
        onTap: onPressed,
        child: Material(
          color: current ? tokens.raised : Colors.transparent,
          shape: shape,
          child: InkWell(
            customBorder: shape,
            onTap: onPressed,
            child: Padding(
              padding: EdgeInsets.only(left: compact ? 10 : 15, right: 10),
              child: Row(
                children: [
                  Icon(
                    done ? Icons.check_circle : icon,
                    size: compact ? 20 : 26,
                    color: done
                        ? tokens.success
                        : current
                        ? tokens.accent
                        : tokens.mutedText,
                  ),
                  SizedBox(width: compact ? 10 : 15),
                  Expanded(
                    child: compact
                        ? name
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                kind,
                                maxLines: 1,
                                style: context.type.muted(
                                  TextSize.s14,
                                  weight: FontWeight.w600,
                                ),
                              ),
                              name,
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
