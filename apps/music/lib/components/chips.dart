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
    this.roomy = false,
    this.tight = false,
    this.open,
    this.height,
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

  /// A little larger on a large screen, where the pills are alone on their row.
  final bool roomy;

  /// With less room on its sides, on a large screen where the row is full.
  final bool tight;

  /// Whether the list under the pill is open: an arrow then says which way it
  /// goes. Null for a pill that opens nothing.
  final bool? open;

  /// Where a drawing asks for another one, beside a field for instance.
  final double? height;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final large = roomy && !compact;
    final snug = tight && !compact;
    final side = compact || snug ? 14.0 : (large ? 20.0 : 18.0);
    final trailing = switch (open) {
      null => this.trailing,
      true => Icons.keyboard_arrow_up,
      false => Icons.keyboard_arrow_down,
    };
    final size = compact
        ? TextSize.s14
        : large
        ? TextSize.s16
        : TextSize.s15;
    final foreground = selected ? tokens.background : tokens.text;
    final quiet = selected ? tokens.background : tokens.mutedText;
    return _ChipShell(
      selected: selected,
      onPressed: onPressed,
      background: selected ? tokens.text : tokens.surface,
      padding: EdgeInsets.only(
        left: side,
        right: trailing == null ? side : (snug ? 8 : (compact ? 12 : 14)),
      ),
      height: height ?? (large ? 46 : CymbraMetrics.touch),
      expanded: open,
      gap: leading != null ? 6 : (count == null ? Gaps.xs : Gaps.sm),
      children: [
        if (leading case final icon?) Icon(icon, size: 20, color: quiet),
        Text(
          label,
          style: context.type.text(
            size,
            weight: FontWeight.w600,
            color: foreground,
          ),
        ),
        if (count case final count?)
          Text(
            '$count',
            style: context.type.text(
              size,
              weight: FontWeight.w600,
              color: quiet,
            ),
          ),
        if (trailing != null) Icon(trailing, size: 18, color: quiet),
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
    final upright = context.isUpright;
    return _ChipShell(
      selected: selected,
      onPressed: onPressed,
      background: selected ? tokens.accent : tokens.raised,
      padding: EdgeInsets.symmetric(
        horizontal: upright ? 18 : (context.metrics.compact ? 14 : 13),
      ),
      gap: Gaps.xs,
      children: [
        if (selected) Icon(Icons.check, size: 16, color: foreground),
        Text(
          label,
          style: context.type.text(
            upright ? TextSize.s15 : TextSize.s14,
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

  static const double _gap = Gaps.sm;

  /// So that a second line does not touch the edges.
  static const double _vertical = 3;

  static double _side(BuildContext context) =>
      context.metrics.compact ? 14 : 18;
  static double _icon(BuildContext context) =>
      context.metrics.compact ? 18 : 20;
  static TextStyle _style(BuildContext context) => context.type.text(
    context.metrics.compact ? TextSize.s13 : TextSize.s15,
    weight: FontWeight.w600,
  );

  /// Whether [label] holds in a chip of this [room], on two lines at most.
  static bool fits(BuildContext context, String label, Size room) {
    final beside = 2 * _side(context) + _icon(context) + _gap;
    if (room.width <= beside) return false;
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: DefaultTextStyle.of(context).style.merge(_style(context)),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 2,
    )..layout(maxWidth: room.width - beside);
    final fits =
        !painter.didExceedMaxLines &&
        painter.height + 2 * _vertical <= room.height;
    painter.dispose();
    return fits;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    return Container(
      constraints: BoxConstraints(minHeight: compact ? 32 : 40),
      padding: EdgeInsets.symmetric(
        horizontal: _side(context),
        vertical: _vertical,
      ),
      decoration: ShapeDecoration(
        color: tokens.raised,
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: _gap,
        children: [
          Icon(icon, size: _icon(context), color: tone.colorIn(tokens)),
          Flexible(child: Text(label, style: _style(context))),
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
    this.height = CymbraMetrics.touch,
    this.expanded,
  });

  final bool selected;
  final VoidCallback? onPressed;
  final Color background;
  final EdgeInsets padding;
  final double gap;
  final double height;

  /// Outlined while what it opens is on screen; null when it opens nothing.
  final bool? expanded;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    enabled: onPressed != null,
    expanded: expanded,
    child: Material(
      color: background,
      shape: StadiumBorder(
        side: expanded ?? false
            ? BorderSide(color: context.tokens.accent, width: 2)
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: height,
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
