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

/// A filter in a bar above a list: ivory once set, with a cross to remove it.
///
/// Drawings: `Refonte-catalogue-filtres-*`, `Refonte-scores-*`.
class FilterPill extends StatelessWidget {
  const FilterPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onPressed,
    this.count,
    this.leading,
    this.trailing,
  });

  final String label;
  final bool selected;
  final VoidCallback? onPressed;

  /// Number of items behind the filter, in the quieter colour.
  final int? count;

  /// For a pill that opens something rather than filters.
  final IconData? leading;

  /// Usually an arrow while the filter is not set, and a cross once it is.
  final IconData? trailing;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final foreground = selected ? tokens.background : tokens.text;
    final quiet = selected ? tokens.background : tokens.mutedText;
    return _ChipShell(
      selected: selected,
      onPressed: onPressed,
      background: selected ? tokens.text : tokens.surface,
      padding: EdgeInsets.only(
        left: compact ? 14 : 18,
        right: trailing == null ? (compact ? 14 : 18) : 12,
      ),
      gap: count == null ? Gaps.xs : Gaps.sm,
      children: [
        if (leading case final icon?) Icon(icon, size: 18, color: quiet),
        Text(
          label,
          style: context.type.text(
            compact ? TextSize.s14 : TextSize.s15,
            weight: FontWeight.w600,
            color: foreground,
          ),
        ),
        if (count case final count?)
          Text(
            '$count',
            style: context.type.text(
              compact ? TextSize.s14 : TextSize.s15,
              weight: FontWeight.w600,
              color: quiet,
            ),
          ),
        if (trailing case final icon?) Icon(icon, size: 18, color: quiet),
      ],
    );
  }
}

/// One answer among several inside a panel: violet with a check once chosen.
///
/// Drawings: `Refonte-catalogue-filtres-*` (panel on the right).
class OptionChip extends StatelessWidget {
  const OptionChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final foreground = selected ? tokens.onAccent : tokens.text;
    return _ChipShell(
      selected: selected,
      onPressed: onPressed,
      background: selected ? tokens.accent : tokens.raised,
      padding: EdgeInsets.symmetric(
        horizontal: context.metrics.compact ? 14 : 13,
      ),
      gap: Gaps.xs,
      children: [
        if (selected) Icon(Icons.check, size: 16, color: foreground),
        Text(
          label,
          style: context.type.text(
            TextSize.s14,
            weight: FontWeight.w600,
            color: foreground,
          ),
        ),
      ],
    );
  }
}

/// A short state that nothing happens on when tapped, such as "offline".
///
/// Drawings: `Refonte-etat-accueil-hors-*`.
class StatusChip extends StatelessWidget {
  const StatusChip({
    super.key,
    required this.label,
    required this.icon,
    this.tone = StatusTone.warning,
  });

  final String label;
  final IconData icon;
  final StatusTone tone;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    return Container(
      constraints: BoxConstraints(minHeight: compact ? 32 : 40),
      padding: EdgeInsets.symmetric(horizontal: compact ? 14 : 18),
      decoration: ShapeDecoration(
        color: tokens.raised,
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: Gaps.sm,
        children: [
          Icon(icon, size: compact ? 18 : 20, color: tone.colorIn(tokens)),
          Flexible(
            child: Text(
              label,
              style: context.type.text(
                compact ? TextSize.s13 : TextSize.s15,
                weight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// What an icon says about a state. The words next to it say it too.
enum StatusTone {
  warning,
  success,
  error;

  Color colorIn(CymbraTokens tokens) => switch (this) {
    StatusTone.warning => tokens.leftHand,
    StatusTone.success => tokens.success,
    StatusTone.error => tokens.error,
  };
}

class _ChipShell extends StatelessWidget {
  const _ChipShell({
    required this.selected,
    required this.onPressed,
    required this.background,
    required this.padding,
    required this.gap,
    required this.children,
  });

  final bool selected;
  final VoidCallback? onPressed;
  final Color background;
  final EdgeInsets padding;
  final double gap;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    enabled: onPressed != null,
    child: Material(
      color: background,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: CymbraMetrics.touch,
            minWidth: CymbraMetrics.touch,
          ),
          child: Padding(
            padding: padding,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: gap,
              children: children,
            ),
          ),
        ),
      ),
    ),
  );
}
