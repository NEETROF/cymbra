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

/// One thing of a list in a window, that can be ticked or changed.
///
/// Drawings: `Refonte-collection-ajouter-*`, `Refonte-collection-gerer-*`.
class WindowRow extends StatelessWidget {
  const WindowRow({
    super.key,
    required this.icon,
    required this.title,
    this.text,
    this.ticked,
    this.onTap,
    this.buttons = const [],
  });

  final IconData icon;
  final String title;
  final String? text;

  /// Whether it is chosen; `null` when there is nothing to choose.
  final bool? ticked;
  final VoidCallback? onTap;
  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final tokens = context.tokens;
    final details = text == null
        ? null
        : Text(
            text!,
            style: context.type.muted(compact ? TextSize.s13 : TextSize.s15),
          );
    final row = ListTile(
      onTap: onTap,
      contentPadding: EdgeInsets.only(right: ticked == null ? 0 : 2),
      minTileHeight: compact ? 47 : 65,
      minVerticalPadding: 0,
      horizontalTitleGap: compact ? 12 : 18,
      leading: Icon(
        icon,
        size: compact ? 22 : 28,
        color: ticked == null ? tokens.mutedText : tokens.accent,
      ),
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.type.text(
          compact ? TextSize.s15 : TextSize.s18,
          weight: FontWeight.w600,
        ),
      ),
      subtitle: compact ? null : details,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: compact ? 12 : 4,
        children: [
          if (compact) ?details,
          if (ticked case final ticked?) _Tick(ticked),
          ...buttons,
        ],
      ),
    );
    return ticked == null
        ? row
        : MergeSemantics(
            child: Semantics(checked: ticked, child: row),
          );
  }
}

class _Tick extends StatelessWidget {
  const _Tick(this.on);

  final bool on;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return SizedBox.square(
      dimension: 26,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: on ? tokens.accent : null,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: on
                ? BorderSide.none
                : BorderSide(color: tokens.mutedText, width: 2),
          ),
        ),
        child: on ? Icon(Icons.check, size: 20, color: tokens.onAccent) : null,
      ),
    );
  }
}

/// The answers of a question that need no explanation, one of them chosen.
///
/// Drawings: `Refonte-signaler-*`.
class WindowAnswers<T extends Object> extends StatelessWidget {
  const WindowAnswers({
    super.key,
    required this.answers,
    required this.selected,
    required this.onSelected,
  });

  final Map<T, String> answers;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final tokens = context.tokens;
    return RadioGroup<T>(
      groupValue: selected,
      onChanged: (value) {
        if (value != null) onSelected(value);
      },
      child: Column(
        spacing: compact ? 4 : 8,
        children: [
          for (final MapEntry(key: value, value: label) in answers.entries)
            RadioListTile<T>(
              value: value,
              dense: true,
              visualDensity: VisualDensity.standard,
              minTileHeight: compact ? 46 : 50,
              horizontalTitleGap: compact ? 2 : 6,
              contentPadding: EdgeInsets.symmetric(
                horizontal: compact ? 4 : 10,
              ),
              tileColor: tokens.raised,
              selected: value == selected,
              selectedTileColor: tokens.accentSoft,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(compact ? 12 : 16),
                side: value == selected
                    ? BorderSide(color: tokens.accent, width: 2)
                    : BorderSide.none,
              ),
              title: Text(
                label,
                style: context.type.text(
                  compact ? TextSize.s15 : TextSize.s18,
                  weight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Why what was typed above cannot be used.
///
/// Drawings: `Refonte-collection-renommer-*`.
class WindowFieldError extends StatelessWidget {
  const WindowFieldError({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Text(
      text,
      style: context.type.text(
        context.metrics.compact ? TextSize.s13 : TextSize.s15,
        weight: FontWeight.w600,
        color: context.tokens.error,
      ),
    ),
  );
}
