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

/// Progress in steps: those done, the one in hand, those left.
///
/// Drawings: `Refonte-batterie-regler-piece-*`, `Refonte-lecon-*`.
class StepBar extends StatelessWidget {
  const StepBar({
    super.key,
    required this.done,
    required this.total,
    required this.semanticLabel,
    this.achieved = false,
  });

  final int done;
  final int total;
  final String semanticLabel;

  /// Whether a step done is a success, as in a lesson, and not only a stage
  /// left behind.
  final bool achieved;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    return Semantics(
      label: semanticLabel,
      child: Row(
        spacing: total > 12
            ? 3
            : achieved && compact
            ? 4
            : 6,
        children: [
          for (var i = 0; i < total; i++)
            Expanded(
              child: SizedBox(
                height: compact ? 6 : 8,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    shape: const StadiumBorder(),
                    color: i < done
                        ? (achieved ? tokens.success : tokens.accent)
                        : i == done
                        ? (achieved ? tokens.accent : tokens.text)
                        : tokens.raised,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
