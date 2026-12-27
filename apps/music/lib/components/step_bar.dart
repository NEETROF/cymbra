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

/// Where the player is in a short series of steps: one part per step, done,
/// current or still to come.
///
/// Drawings: `Refonte-lecon-*`.
class StepBar extends StatelessWidget {
  const StepBar({
    super.key,
    required this.done,
    required this.total,
    required this.semanticLabel,
  });

  /// Steps behind the player; the next one is the current one.
  final int done;
  final int total;

  /// Says the step in words.
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    return Semantics(
      label: semanticLabel,
      child: SizedBox(
        height: compact ? 6 : 8,
        child: Row(
          spacing: compact ? 4 : 6,
          children: [
            for (var i = 0; i < total; i++)
              Expanded(
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: i < done
                        ? tokens.success
                        : (i == done ? tokens.accent : tokens.raised),
                    shape: const StadiumBorder(),
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
