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
import '../theme/cymbra_type.dart';

/// The small square of a colour that stands for a hand, or a piece of the kit.
class ColourMark extends StatelessWidget {
  const ColourMark({super.key, required this.color, this.size = 9});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(3),
      ),
    ),
  );
}

/// The part of a piece a score is about, after its colour.
///
/// Drawings: `Refonte-scores-*`, `Refonte-partiel-echange-*`.
class MarkedText extends StatelessWidget {
  const MarkedText({
    super.key,
    required this.text,
    required this.color,
    this.maxLines,
  });

  final String text;
  final Color color;

  /// Any number of lines when null.
  final int? maxLines;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 6,
    children: [
      ColourMark(color: color),
      Flexible(
        child: Text(
          text,
          maxLines: maxLines,
          overflow: maxLines == null ? null : TextOverflow.ellipsis,
          style: context.type.text(
            context.metrics.compact ? TextSize.s12 : TextSize.s14,
            weight: FontWeight.w600,
          ),
        ),
      ),
    ],
  );
}
