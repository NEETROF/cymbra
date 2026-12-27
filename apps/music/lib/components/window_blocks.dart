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

double _radius(BuildContext context) => context.metrics.compact ? 12 : 16;

/// The look of everything one fills in a window.
InputDecoration _decoration(BuildContext context, {bool large = false}) {
  final tokens = context.tokens;
  final compact = context.metrics.compact;
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        gapPadding: 0,
        borderRadius: BorderRadius.circular(_radius(context)),
        borderSide: BorderSide(color: color, width: width),
      );
  return InputDecoration(
    isDense: true,
    filled: true,
    fillColor: tokens.raised,
    contentPadding: EdgeInsets.symmetric(
      horizontal: compact ? 14 : 18,
      vertical: large ? (compact ? 10 : 14) : (compact ? 13 : 17),
    ),
    border: border(tokens.mutedText),
    enabledBorder: border(tokens.mutedText),
    focusedBorder: border(tokens.accent, 1.5),
  );
}

TextStyle _valueStyle(BuildContext context) => context.metrics.compact
    ? context.type.text(TextSize.s15, height: 20 / 15)
    : context.type.text(TextSize.s17, height: 24 / 17);

class _Labelled extends StatelessWidget {
  const _Labelled({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: compact ? 4 : 8,
      children: [
        ExcludeSemantics(
          child: Text(
            label,
            style: context.type.text(
              compact ? TextSize.s13 : TextSize.s16,
              weight: FontWeight.w600,
            ),
          ),
        ),
        Semantics(label: label, child: child),
      ],
    );
  }
}

/// A text to type in a window, its name above it.
///
/// Drawings: `Refonte-son-renommer-*`, `Refonte-proposer-son-refuse-*`.
class WindowField extends StatelessWidget {
  const WindowField({
    super.key,
    required this.label,
    required this.controller,
    this.large = false,
    this.autofocus = false,
    this.onChanged,
    this.onSubmitted,
  });

  final String label;
  final TextEditingController controller;

  /// Several lines, for an explanation.
  final bool large;
  final bool autofocus;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) => _Labelled(
    label: label,
    child: TextField(
      controller: controller,
      autofocus: autofocus,
      minLines: large ? (context.metrics.compact ? 3 : 4) : 1,
      maxLines: large ? (context.metrics.compact ? 3 : 4) : 1,
      style: _valueStyle(context),
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      decoration: _decoration(context, large: large),
    ),
  );
}

/// A value picked in a short list, that looks like a [WindowField].
///
/// Drawings: `Refonte-proposer-son-refuse-*` ("Licence").
class WindowPicker<T> extends StatelessWidget {
  const WindowPicker({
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
  Widget build(BuildContext context) => _Labelled(
    label: label,
    child: DropdownButtonFormField<T>(
      initialValue: selected,
      isExpanded: true,
      icon: const SizedBox.shrink(),
      borderRadius: BorderRadius.circular(_radius(context)),
      dropdownColor: context.tokens.raised,
      style: _valueStyle(context),
      decoration: _decoration(context),
      items: [
        for (final value in values)
          DropdownMenuItem(
            value: value,
            child: Text(
              labelOf(value),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: (value) {
        if (value != null) onSelected(value);
      },
    ),
  );
}

/// What the window is about: a file, an answer received.
///
/// Drawings: `Refonte-son-ajouter-*`, `Refonte-son-refus-*`.
class WindowNote extends StatelessWidget {
  const WindowNote({
    super.key,
    required this.icon,
    required this.title,
    this.text,
    this.error = false,
  });

  final IconData icon;
  final String title;
  final String? text;

  /// Something went wrong, or was refused.
  final bool error;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    return Container(
      constraints: BoxConstraints(minHeight: compact ? 58 : 78),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 15 : 22,
        vertical: compact ? 8 : 12,
      ),
      decoration: BoxDecoration(
        color: tokens.raised,
        borderRadius: BorderRadius.circular(_radius(context)),
        border: error ? Border.all(color: tokens.error) : null,
      ),
      // ignore: repeated_structure, the others are screens not redesigned yet
      child: Row(
        spacing: compact ? 11 : 16,
        children: [
          Icon(
            icon,
            size: compact ? 22 : 28,
            color: error ? tokens.error : tokens.accent,
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: context.type.text(
                    compact ? TextSize.s14 : TextSize.s18,
                    weight: FontWeight.w600,
                    color: error ? tokens.error : null,
                  ),
                ),
                if (text case final text?)
                  Text(
                    text,
                    style: context.type.muted(
                      compact ? TextSize.s13 : TextSize.s16,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One answer among a few, each with what it means.
typedef WindowChoice<T> = ({T value, String label, String detail});

/// The answers of a question, one of them chosen.
///
/// Drawings: `Refonte-proposer-son-*` (licences).
class WindowChoices<T> extends StatelessWidget {
  const WindowChoices({
    super.key,
    required this.choices,
    required this.selected,
    required this.onSelected,
  });

  final List<WindowChoice<T>> choices;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: compact ? 4 : 8,
      children: [
        for (final choice in choices)
          _ChoiceLine(
            label: choice.label,
            detail: choice.detail,
            selected: choice.value == selected,
            onTap: () => onSelected(choice.value),
          ),
      ],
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
  final String detail;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final mark = compact ? 18.0 : 22.0;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      child: Material(
        color: selected ? tokens.accentSoft : tokens.raised,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(_radius(context)),
          side: selected
              ? BorderSide(color: tokens.accent, width: 2)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: compact ? 52 : 62),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 18),
              child: Row(
                spacing: compact ? 12 : 16,
                children: [
                  Container(
                    width: mark,
                    height: mark,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selected ? tokens.accent : tokens.mutedText,
                        width: selected ? (compact ? 6 : 7) : 2,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: context.type.text(
                            compact ? TextSize.s15 : TextSize.s18,
                            weight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          detail,
                          style: context.type.muted(
                            compact ? TextSize.s12 : TextSize.s15,
                          ),
                        ),
                      ],
                    ),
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

/// Something to agree to before acting.
///
/// Drawings: `Refonte-proposer-son-*` ("J’ai le droit de…").
class WindowCheck extends StatelessWidget {
  const WindowCheck({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    return MergeSemantics(
      child: Semantics(
        checked: value,
        child: InkWell(
          onTap: () => onChanged(!value),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: CymbraMetrics.touch),
            child: Row(
              spacing: Gaps.md,
              children: [
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: value ? tokens.accent : null,
                    border: value
                        ? null
                        : Border.all(color: tokens.mutedText, width: 2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: value
                      ? Icon(Icons.check, size: 20, color: tokens.onAccent)
                      : null,
                ),
                Expanded(
                  child: Text(
                    label,
                    style: context.type.text(
                      compact ? TextSize.s14 : TextSize.s17,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One line of a list in a window: a sign, a name, its state.
typedef WindowLine = ({IconData icon, String title, String text});

/// A short list with lines between its entries.
///
/// Drawings: `Refonte-sons-proposes-*`.
class WindowList extends StatelessWidget {
  const WindowList({super.key, required this.lines});

  final List<WindowLine> lines;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (index, line) in lines.indexed) ...[
        if (index > 0) const Divider(),
        MergeSemantics(child: _ListLine(line)),
      ],
    ],
  );
}

class _ListLine extends StatelessWidget {
  const _ListLine(this.line);

  final WindowLine line;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final title = Text(
      line.title,
      style: context.type.text(
        compact ? TextSize.s15 : TextSize.s18,
        weight: FontWeight.w600,
      ),
    );
    final text = Text(
      line.text,
      textAlign: compact ? TextAlign.end : TextAlign.start,
      style: context.type.muted(compact ? TextSize.s13 : TextSize.s15),
    );
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: compact ? 47 : 65),
      child: Row(
        children: [
          SizedBox(
            width: compact ? 36 : 46,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: EdgeInsets.only(left: compact ? 3 : 1),
                child: Icon(
                  line.icon,
                  size: compact ? 21 : 26,
                  color: context.tokens.mutedText,
                ),
              ),
            ),
          ),
          if (compact) ...[
            Expanded(child: title),
            const SizedBox(width: Gaps.md),
            Expanded(child: text),
          ] else
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [title, text],
              ),
            ),
        ],
      ),
    );
  }
}
