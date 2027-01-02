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

/// Five stars to rate with.
///
/// Drawings: `Refonte-bilan-*`, `Refonte-bilan-avis-*`.
class StarRating extends StatelessWidget {
  const StarRating({
    super.key,
    required this.value,
    required this.labelOf,
    required this.onSelected,
    this.starSize = 28,
  });

  /// Number of stars given, 0 for none yet.
  final int value;
  final String Function(int stars) labelOf;

  /// Null once the rating is given.
  final ValueChanged<int>? onSelected;
  final double starSize;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var star = 1; star <= 5; star++)
          IconButton(
            key: Key('star-$star'),
            tooltip: labelOf(star),
            iconSize: starSize,
            isSelected: star <= value,
            constraints: BoxConstraints(
              minWidth: starSize + 20,
              minHeight: CymbraMetrics.touch,
            ),
            onPressed: onSelected == null ? null : () => onSelected!(star),
            icon: Icon(
              star <= value ? Icons.star_rounded : Icons.star_border_rounded,
              color: star <= value ? tokens.accent : tokens.mutedText,
            ),
          ),
      ],
    );
  }
}
