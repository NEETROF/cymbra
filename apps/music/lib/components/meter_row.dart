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
import '../theme/cymbra_type.dart';

/// One part of a score: its name, its value and a thin bar.
///
/// Drawings: `Refonte-bilan-*`.
class MeterRow extends StatelessWidget {
  const MeterRow({
    super.key,
    required this.label,
    required this.value,
    required this.text,
    this.note,
  });

  final String label;

  /// From 0 to 1, and as written.
  final double value;
  final String text;

  /// A detail under the bar.
  final String? note;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: context.type.text(
                    TextSize.s16,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
              Text(text, style: context.type.title(TitleSize.s18)),
            ],
          ),
          const SizedBox(height: 5),
          SizedBox(
            height: 6,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: tokens.raised,
                borderRadius: BorderRadius.circular(3),
              ),
              child: FractionallySizedBox(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: value.clamp(0, 1).toDouble(),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: tokens.text,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
          ),
          if (note case final note?) ...[
            const SizedBox(height: 7),
            Text(note, style: context.type.muted(TextSize.s14)),
          ],
        ],
      ),
    );
  }
}

/// A figure over its name.
class FigureLabel extends StatelessWidget {
  const FigureLabel({super.key, required this.figure, required this.label});

  final String figure;
  final String label;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(figure, maxLines: 1, style: context.type.title(TitleSize.s20)),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.type.muted(
            context.metrics.compact ? TextSize.s12 : TextSize.s14,
            weight: FontWeight.w500,
          ),
        ),
      ],
    ),
  );
}

/// One of the two scores of a run played partly with Wait Mode.
///
/// Drawings: `Refonte-bilan-deux-scores-*`.
class PartialScoreTile extends StatelessWidget {
  const PartialScoreTile({
    super.key,
    required this.label,
    required this.score,
    required this.where,
    required this.detail,
  });

  final String label;
  final String score;

  /// The measures, and the average distance: on large screens only.
  final String? where;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final type = context.type;
    return Container(
      // Higher when the player asked for larger text.
      constraints: BoxConstraints(minHeight: compact ? 58 : 104),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 16,
        vertical: compact ? 5 : 12,
      ),
      decoration: BoxDecoration(
        color: context.tokens.surface,
        borderRadius: BorderRadius.circular(compact ? 12 : 16),
      ),
      child: MergeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: type.muted(
                compact ? TextSize.s12 : TextSize.s14,
                weight: FontWeight.w600,
              ),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  score,
                  style: type.title(compact ? TitleSize.s20 : TitleSize.s28),
                ),
                if (where case final where? when !compact)
                  Expanded(
                    child: Text(
                      where,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: type.muted(TextSize.s13, weight: FontWeight.w500),
                    ),
                  ),
              ],
            ),
            if (!compact)
              Text(
                detail ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: type.muted(TextSize.s13),
              ),
          ],
        ),
      ),
    );
  }
}
