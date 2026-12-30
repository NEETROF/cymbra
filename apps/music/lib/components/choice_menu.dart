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

import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';

/// One line of a [ChoiceMenu].
typedef Choice<T> = ({T value, String label, String? detail});

/// A pill that says the current choice and opens the list of the others.
///
/// Drawings: `Refonte-classements-saisons-*`.
class ChoiceMenu<T> extends StatefulWidget {
  const ChoiceMenu({
    super.key,
    required this.semanticLabel,
    required this.choices,
    required this.selected,
    required this.onSelected,
    this.quiet = false,
  });

  /// What is chosen here, for a screen reader: "Choose a season".
  final String semanticLabel;
  final List<Choice<T>> choices;
  final T selected;
  final ValueChanged<T> onSelected;

  /// Without the pill, for the order of a list.
  final bool quiet;

  @override
  State<ChoiceMenu<T>> createState() => _ChoiceMenuState<T>();
}

class _ChoiceMenuState<T> extends State<ChoiceMenu<T>> {
  final _menu = MenuController();

  /// Under the pill [context] draws, both ending at the same place.
  Offset _under(BuildContext context, double width) {
    final pill = context.size!;
    return Offset(
      pill.width - width,
      pill.height + (context.metrics.compact ? 6 : Gaps.sm),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final width = compact ? 230.0 : 300.0;
    return MenuAnchor(
      controller: _menu,
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(tokens.raised),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        shadowColor: WidgetStatePropertyAll(tokens.shadow),
        elevation: const WidgetStatePropertyAll(12),
        padding: const WidgetStatePropertyAll(EdgeInsets.all(Gaps.sm)),
        minimumSize: WidgetStatePropertyAll(Size(width, 0)),
        maximumSize: WidgetStatePropertyAll(
          Size(width, MediaQuery.sizeOf(context).height * .62),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(compact ? 16 : 20),
          ),
        ),
      ),
      menuChildren: [
        for (final choice in widget.choices)
          _ChoiceLine(
            label: choice.label,
            detail: choice.detail,
            selected: choice.value == widget.selected,
            onTap: () {
              _menu.close();
              widget.onSelected(choice.value);
            },
          ),
      ],
      builder: (context, menu, _) => Semantics(
        label: widget.semanticLabel,
        child: TextButton.icon(
          onPressed: () => menu.isOpen
              ? menu.close()
              : menu.open(position: _under(context, width)),
          iconAlignment: IconAlignment.end,
          icon: Icon(Icons.expand_more, size: 20, color: tokens.mutedText),
          label: Text(
            widget.choices
                .firstWhere((choice) => choice.value == widget.selected)
                .label,
          ),
          style:
              cymbraButtonStyle(
                tokens,
                context.metrics,
                size: ButtonSize.medium,
                background: widget.quiet ? Colors.transparent : tokens.surface,
                foreground: widget.quiet ? tokens.mutedText : tokens.text,
              ).copyWith(
                minimumSize: WidgetStatePropertyAll(
                  widget.quiet
                      ? const Size(0, CymbraMetrics.touch)
                      : compact
                      ? const Size(172, 44)
                      : const Size(216, 52),
                ),
                padding: widget.quiet
                    ? const WidgetStatePropertyAll(EdgeInsets.zero)
                    : null,
                textStyle: WidgetStatePropertyAll(
                  context.type.text(
                    compact
                        ? TextSize.s14
                        : widget.quiet
                        ? TextSize.s15
                        : TextSize.s16,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
        ),
      ),
    );
  }
}

class _ChoiceLine extends StatelessWidget {
  const _ChoiceLine({
    required this.label,
    required this.detail,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String? detail;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: MenuItemButton(
        onPressed: onTap,
        closeOnActivate: false,
        style: ButtonStyle(
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          minimumSize: WidgetStatePropertyAll(
            Size(compact ? 214 : 284, compact ? 46 : 54),
          ),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 12),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          backgroundColor: WidgetStatePropertyAll(
            selected ? tokens.accentSoft : Colors.transparent,
          ),
          foregroundColor: WidgetStatePropertyAll(
            selected ? tokens.accent : tokens.text,
          ),
          textStyle: WidgetStatePropertyAll(
            context.type.text(
              compact ? TextSize.s14 : TextSize.s16,
              weight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
        trailingIcon: switch (detail) {
          null => null,
          final detail => Text(
            detail,
            style: context.type.muted(
              compact ? TextSize.s12 : TextSize.s14,
              weight: FontWeight.w500,
            ),
          ),
        },
        child: Text(label),
      ),
    );
  }
}
