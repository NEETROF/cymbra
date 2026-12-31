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

/// What the steps of a [StepBar] are.
enum StepLook {
  /// Stages left behind.
  stages,

  /// A step done is a success, as in a lesson.
  lesson,

  /// A step done says nothing of how it went, as in a test.
  test,
}

/// Progress in steps: those done, the one in hand, those left.
///
/// Drawings: `Refonte-batterie-regler-piece-*`, `Refonte-lecon-*`,
/// `Refonte-test-*`.
class StepBar extends StatelessWidget {
  const StepBar({
    super.key,
    required this.done,
    required this.total,
    required this.semanticLabel,
    this.look = StepLook.stages,
  });

  final int done;
  final int total;
  final String semanticLabel;

  final StepLook look;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final (behind, current) = switch (look) {
      StepLook.stages => (tokens.accent, tokens.text),
      StepLook.lesson => (tokens.success, tokens.accent),
      StepLook.test => (tokens.accent.withValues(alpha: .44), tokens.accent),
    };
    return Semantics(
      label: semanticLabel,
      child: Row(
        spacing: total > 12
            ? 3
            : look != StepLook.stages && compact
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
                        ? behind
                        : i == done
                        ? current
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
