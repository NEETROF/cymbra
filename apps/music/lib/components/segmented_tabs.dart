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

/// A few views or values side by side in one pill, one of them current.
///
/// The tabs with a line under the name are Flutter's [TabBar], styled by the
/// theme.
///
/// Drawings: `Refonte-catalogue-*` ("Tout / Mes partitions"),
/// `Refonte-reglages-app-*` (theme, language), the instrument switch of the
/// rail.
class SegmentedTabs<T> extends StatelessWidget {
  const SegmentedTabs({
    super.key,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
    this.onCard = false,
    this.expand = false,
    this.height,
    this.textSize,
  });

  final List<T> values;
  final T selected;
  final String Function(T value) labelOf;
  final ValueChanged<T> onSelected;

  /// Whether it stands on a card or on the rail rather than on the page.
  final bool onCard;

  /// Fills the width, with equal parts.
  final bool expand;

  /// Height of the whole pill, where a drawing asks for another one.
  final double? height;
  final TextSize? textSize;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final entries = [
      for (final value in values)
        _Segment(
          label: labelOf(value),
          current: value == selected,
          onTap: () => onSelected(value),
          onCard: onCard,
          height: (height ?? (onCard ? 48 : 44)) - 8,
          padding: expand ? Gaps.sm : (onCard ? 12 : 18),
          size:
              textSize ??
              (context.metrics.compact ? TextSize.s14 : TextSize.s15),
        ),
    ];
    return Material(
      color: onCard ? tokens.raised : tokens.surface,
      shape: const StadiumBorder(),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          children: [
            for (final entry in entries)
              expand ? Expanded(child: entry) : Flexible(child: entry),
          ],
        ),
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.current,
    required this.onTap,
    required this.onCard,
    required this.height,
    required this.padding,
    required this.size,
  });

  final String label;
  final bool current;
  final VoidCallback onTap;
  final bool onCard;
  final double height;
  final double padding;
  final TextSize size;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Semantics(
      button: true,
      selected: current,
      inMutuallyExclusiveGroup: true,
      // The tap area is as high as the outer pill, the drawn one 4 less on
      // each side.
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: current ? tokens.text : null,
              shape: const StadiumBorder(),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: height,
                minWidth: CymbraMetrics.touch,
              ),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: padding),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.text(
                      size,
                      weight: FontWeight.w600,
                      color: current ? tokens.background : tokens.mutedText,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
