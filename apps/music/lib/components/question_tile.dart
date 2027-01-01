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

import '../layout/device_class.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';

/// A question that opens on its answer, in a list separated by lines.
///
/// Drawings: `Refonte-aide-*`.
class QuestionTile extends StatelessWidget {
  const QuestionTile({
    super.key,
    required this.question,
    required this.answer,
    required this.open,
    required this.onPressed,
    this.height = 0,
    this.separated = true,
  });

  final String question;
  final String answer;
  final bool open;
  final VoidCallback onPressed;

  /// The least height of the whole tile, so that a short list fills its panel.
  final double height;

  /// Whether a line stands above it.
  final bool separated;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final upright = context.isUpright;
    final side = compact ? 16.0 : 28.0;
    final header = Padding(
      padding: EdgeInsets.only(left: side, right: compact ? 13 : 23),
      child: Row(
        spacing: Gaps.md,
        children: [
          Expanded(
            child: Text(
              question,
              style: context.type.text(
                compact
                    ? TextSize.s15
                    : upright
                    ? TextSize.s19
                    : TextSize.s20,
                weight: FontWeight.w600,
              ),
            ),
          ),
          Icon(
            open ? Icons.expand_less : Icons.expand_more,
            size: compact ? 22 : 26,
            color: tokens.mutedText,
          ),
        ],
      ),
    );
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        border: separated ? Border(top: BorderSide(color: tokens.line)) : null,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: height),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              button: true,
              expanded: open,
              child: InkWell(
                onTap: onPressed,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: open
                        ? (compact ? 48 : (upright ? 68 : 84))
                        : height,
                  ),
                  child: Align(heightFactor: 1, child: header),
                ),
              ),
            ),
            if (open)
              Padding(
                padding: EdgeInsets.only(
                  left: side,
                  right: compact || upright ? side : side + 30,
                  bottom: compact ? 14 : 16,
                ),
                child: Text(
                  answer,
                  style: context.type.muted(
                    compact
                        ? TextSize.s14
                        : upright
                        ? TextSize.s17
                        : TextSize.s18,
                    height: compact ? 1.43 : 1.5,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
