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

import '../painters/excerpt_painter.dart';
import '../state/run_review.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';

/// What the signs over the notes mean.
///
/// Drawings: `Refonte-bilan-*`.
class MistakeLegend extends StatelessWidget {
  const MistakeLegend({super.key, required this.entries});

  final List<(MistakeKind, String)> entries;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final tokens = context.tokens;
    final radius = compact ? 8.0 : 11.0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: compact ? 16 : 26,
      children: [
        for (final (kind, words) in entries)
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: compact ? 6 : 9,
            children: [
              CustomPaint(
                size: Size.square(radius * 2),
                // The very signs of the paper, whatever the theme.
                painter: _SignPainter(
                  kind,
                  tokens.onPaper.error,
                  tokens.onPaper.paper,
                ),
              ),
              Text(
                words,
                style: context.type.muted(
                  compact ? TextSize.s13 : TextSize.s15,
                  weight: FontWeight.w500,
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _SignPainter extends CustomPainter {
  const _SignPainter(this.kind, this.error, this.paper);

  final MistakeKind kind;
  final Color error;
  final Color paper;

  @override
  void paint(Canvas canvas, Size size) => paintMistakeMark(
    canvas,
    size.center(Offset.zero),
    size.width / 2,
    kind,
    error: error,
    paper: paper,
  );

  @override
  bool shouldRepaint(_SignPainter old) => old.kind != kind;
}

/// A measure to practise, with the number of notes to redo in it. On paper.
class MeasureChip extends StatelessWidget {
  const MeasureChip({
    super.key,
    required this.label,
    required this.count,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final color = selected ? tokens.onError : tokens.text;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? tokens.error : const Color(0xFFEADFC9),
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: Container(
            height: CymbraMetrics.touch,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                Text(
                  label,
                  style: context.type.text(
                    TextSize.s15,
                    weight: FontWeight.w600,
                    color: color,
                  ),
                ),
                Text(
                  '$count',
                  style: context.type.text(
                    TextSize.s15,
                    weight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
