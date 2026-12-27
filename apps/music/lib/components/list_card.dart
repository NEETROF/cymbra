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
import 'segmented_tabs.dart';

double _margin(BuildContext context) => context.metrics.compact ? 16 : 28;

/// Rows of the same subject on one card, a line between them.
///
/// Drawings: `Refonte-reglages-app-*`, `Refonte-connexions-*`,
/// `Refonte-credits-*`.
class ListCard extends StatelessWidget {
  const ListCard({super.key, this.title, required this.children, this.edge});

  /// Left out on a phone, where the group is already named beside the card.
  final String? title;
  final List<Widget> children;

  /// The space above the first row and below the last one of a card without a
  /// title, when its rows need less than usual.
  final double? edge;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final margin = _margin(context);
    return Card(
      child: Padding(
        padding: EdgeInsets.only(
          top: edge ?? (title == null ? 10 : 23),
          bottom: edge ?? (compact ? 10 : 12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title case final title?)
              Padding(
                padding: EdgeInsets.fromLTRB(margin, 0, margin, 11),
                child: Semantics(
                  header: true,
                  child: Text(title, style: context.type.title(TitleSize.s24)),
                ),
              ),
            for (final (index, child) in children.indexed)
              CustomPaint(
                foregroundPainter: index == 0
                    ? null
                    : _LinePainter(context.tokens.line, margin),
                child: child,
              ),
          ],
        ),
      ),
    );
  }
}

/// The line above a row, drawn over it so that the row keeps its height.
class _LinePainter extends CustomPainter {
  const _LinePainter(this.color, this.margin);

  final Color color;
  final double margin;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRect(
    Rect.fromLTWH(margin, 0, size.width - 2 * margin, 1),
    Paint()..color = color,
  );

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.color != color || old.margin != margin;
}

/// One line that leads somewhere, does something, or states a value.
class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    required this.icon,
    required this.label,
    this.value,
    this.trailing,
    this.onTap,
    this.enabled = true,
  });

  final IconData icon;
  final String label;

  /// Shown at the end, in the quieter colour.
  final String? value;

  /// An arrow when it opens a page, another sign when it leaves the app.
  final IconData? trailing;

  /// Null for a line that only states a value.
  final VoidCallback? onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    return MergeSemantics(
      child: Semantics(
        button: onTap != null,
        enabled: onTap == null ? null : enabled,
        child: InkWell(
          onTap: enabled ? onTap : null,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: compact ? 52 : 60),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: _margin(context),
                vertical: Gaps.sm,
              ),
              child: Row(
                spacing: compact ? 12 : 16,
                children: [
                  Icon(icon, size: compact ? 20 : 24, color: tokens.mutedText),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      spacing: Gaps.sm,
                      children: [
                        Flexible(
                          child: Text(
                            label,
                            style: context.type.text(
                              compact ? TextSize.s15 : TextSize.s17,
                              weight: FontWeight.w600,
                              color: enabled ? tokens.text : tokens.mutedText,
                            ),
                          ),
                        ),
                        if (value case final value?)
                          Flexible(
                            child: Text(
                              value,
                              textAlign: TextAlign.end,
                              style: context.type.muted(
                                compact ? TextSize.s14 : TextSize.s16,
                                weight: FontWeight.w500,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (trailing case final trailing?)
                    Icon(trailing, size: 20, color: tokens.mutedText),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One line with a switch, and what it changes under its name.
class ListSwitchRow extends StatelessWidget {
  const ListSwitchRow({
    super.key,
    required this.label,
    required this.hint,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String hint;
  final bool value;

  /// Null while the choice cannot be changed.
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final onChanged = this.onChanged;
    return MergeSemantics(
      child: InkWell(
        onTap: onChanged == null ? null : () => onChanged(!value),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: compact ? 74 : 88),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: _margin(context),
              vertical: Gaps.md,
            ),
            child: Row(
              spacing: Gaps.lg,
              children: [
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      _Name(label),
                      Text(
                        hint,
                        style: context.type.muted(
                          compact ? TextSize.s13 : TextSize.s15,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: value,
                  onChanged: onChanged,
                  padding: EdgeInsets.zero,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One choice among a few, all visible.
class ListChoiceRow<T> extends StatelessWidget {
  const ListChoiceRow({
    super.key,
    required this.label,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
  });

  final String label;
  final List<T> values;
  final T selected;
  final String Function(T value) labelOf;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        _margin(context),
        compact ? 9 : 14,
        _margin(context),
        compact ? 10 : 24,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: compact ? 8 : 10,
        children: [
          _Name(label),
          SegmentedTabs(
            values: values,
            selected: selected,
            labelOf: labelOf,
            onSelected: onSelected,
            onCard: true,
            expand: true,
          ),
        ],
      ),
    );
  }
}

/// A work or a sound, its author under it and its licence at the end.
class ListCreditRow extends StatelessWidget {
  const ListCreditRow({
    super.key,
    required this.name,
    required this.author,
    this.licence,
    this.onTap,
  });

  final String name;
  final String author;
  final String? licence;

  /// Set on a line that leads to another page.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final size = compact ? TextSize.s13 : TextSize.s15;
    return MergeSemantics(
      child: Semantics(
        button: onTap != null,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: compact ? 56 : 60),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: _margin(context),
                vertical: 6,
              ),
              child: Row(
                spacing: Gaps.lg,
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Name(name),
                        Text(author, style: context.type.muted(size)),
                      ],
                    ),
                  ),
                  if (licence case final licence?)
                    Text(
                      licence,
                      style: context.type.muted(size, weight: FontWeight.w600),
                    ),
                  if (onTap != null)
                    Icon(
                      Icons.chevron_right,
                      size: 20,
                      color: context.tokens.mutedText,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One line with a sign, a name, its state under it, and an action at the end.
class ListActionRow extends StatelessWidget {
  const ListActionRow({
    super.key,
    required this.mark,
    required this.name,
    required this.state,
    required this.action,
  });

  final Widget mark;
  final String name;
  final String state;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: compact ? 72 : 96),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: _margin(context),
          vertical: Gaps.sm,
        ),
        child: Row(
          children: [
            SizedBox(width: 32, child: Center(child: mark)),
            SizedBox(width: compact ? 16 : 24),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 3,
                children: [
                  Text(
                    name,
                    style: context.type.text(
                      compact ? TextSize.s16 : TextSize.s20,
                      weight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    state,
                    style: context.type.muted(
                      compact ? TextSize.s13 : TextSize.s16,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: Gaps.md),
            action,
          ],
        ),
      ),
    );
  }
}

/// Stands where a row has nothing to do, and says why.
class ListRowRemark extends StatelessWidget {
  const ListRowRemark(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: context.type.muted(
      context.metrics.compact ? TextSize.s14 : TextSize.s16,
      weight: FontWeight.w600,
    ),
  );
}

class _Name extends StatelessWidget {
  const _Name(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: context.type.text(
      context.metrics.compact ? TextSize.s15 : TextSize.s17,
      weight: FontWeight.w600,
    ),
  );
}

/// What applies to the card above it, in the quieter colour.
class ListNote extends StatelessWidget {
  const ListNote(this.text, {super.key, this.size, this.above});

  final String text;
  final TextSize? size;

  /// The space between the card and the note.
  final double? above;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      _margin(context),
      above ?? (context.metrics.compact ? 14 : 16),
      _margin(context),
      0,
    ),
    child: Text(
      text,
      style: context.type.muted(
        size ?? (context.metrics.compact ? TextSize.s14 : TextSize.s15),
      ),
    ),
  );
}
