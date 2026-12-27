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

import '../l10n/gen/app_localizations.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';

/// A text field with its name above it.
///
/// Drawings: `Refonte-connexion-email-*`, `Refonte-connexion-compte-*`,
/// `Refonte-connexion-oubli-*`, `Refonte-mot-de-passe-ajouter-*`,
/// `Refonte-supprimer-compte-mot-de-passe-*`.
class LabelledField extends StatefulWidget {
  const LabelledField({
    super.key,
    required this.label,
    required this.controller,
    this.fieldKey,
    this.hint,
    this.error,
    this.obscure = false,
    this.enabled = true,
    this.keyboardType,
    this.autofillHints,
    this.textInputAction,
    this.onChanged,
    this.onSubmitted,
    this.trailing,
    this.minHeight,
    this.textSize,
  });

  final String label;
  final TextEditingController controller;

  /// Key of the text field itself, for the tests.
  final Key? fieldKey;

  /// A condition to meet, at the end of the line of the name.
  final String? hint;

  /// Why what was typed was refused.
  final String? error;

  /// Hides what is typed, with a button to show it.
  final bool obscure;
  final bool enabled;
  final TextInputType? keyboardType;
  final Iterable<String>? autofillHints;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  /// An action at the end of the field, such as "paste".
  final Widget? trailing;

  /// Height of the box, when the drawing gives another than the usual one.
  final double? minHeight;

  /// Size of what is typed, smaller for a long code.
  final TextSize? textSize;

  @override
  State<LabelledField> createState() => _LabelledFieldState();
}

class _LabelledFieldState extends State<LabelledField> {
  late bool _hidden = widget.obscure;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final l10n = AppLocalizations.of(context);
    final minHeight = widget.minHeight ?? (compact ? 48 : 58);
    final textSize = widget.textSize ?? (compact ? TextSize.s16 : TextSize.s18);
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(CymbraMetrics.entry),
          borderSide: BorderSide(color: color, width: width),
        );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: compact ? 2 : 4,
      children: [
        FieldLabel(widget.label, hint: widget.hint),
        Semantics(
          label: widget.label,
          child: TextField(
            key: widget.fieldKey,
            controller: widget.controller,
            enabled: widget.enabled,
            obscureText: _hidden,
            autocorrect: false,
            enableSuggestions: !widget.obscure,
            keyboardType: widget.keyboardType,
            autofillHints: widget.autofillHints,
            textInputAction: widget.textInputAction,
            onChanged: widget.onChanged,
            onSubmitted: widget.onSubmitted,
            style: context.type.text(textSize),
            decoration: InputDecoration(
              isDense: true,
              // Otherwise a computer takes 8 off the height.
              visualDensity: VisualDensity.standard,
              filled: true,
              fillColor: tokens.surface,
              constraints: BoxConstraints(minHeight: minHeight),
              contentPadding: EdgeInsets.symmetric(
                horizontal: 16,
                vertical: (minHeight - textSize.size * 1.4) / 2,
              ),
              border: border(tokens.mutedText),
              enabledBorder: border(tokens.mutedText),
              disabledBorder: border(tokens.line),
              focusedBorder: border(tokens.accent, 2),
              errorBorder: border(tokens.error),
              focusedErrorBorder: border(tokens.error, 2),
              errorText: widget.error,
              errorMaxLines: 3,
              errorStyle: context.type.text(
                compact ? TextSize.s13 : TextSize.s15,
                weight: FontWeight.w600,
                color: tokens.error,
              ),
              suffixIcon: widget.obscure
                  ? IconButton(
                      icon: Icon(
                        _hidden
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 22,
                        color: tokens.mutedText,
                      ),
                      tooltip: _hidden ? l10n.passwordShow : l10n.passwordHide,
                      onPressed: () => setState(() => _hidden = !_hidden),
                    )
                  : widget.trailing,
            ),
          ),
        ),
      ],
    );
  }
}

/// The name above a field, with a condition at the end of the line.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.label, {super.key, this.hint});

  final String label;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return ExcludeSemantics(
      excluding: hint == null,
      child: Row(
        spacing: Gaps.sm,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              label,
              style: context.type.text(
                compact ? TextSize.s13 : TextSize.s15,
                weight: FontWeight.w600,
              ),
            ),
          ),
          if (hint case final hint?)
            Flexible(
              child: Text(
                hint,
                textAlign: TextAlign.end,
                style: context.type.muted(
                  compact ? TextSize.s12 : TextSize.s14,
                  weight: FontWeight.w500,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A field whose value is picked in a list, so that no keyboard opens.
///
/// Drawing: `Refonte-profil-age-*`.
class PickerField<T> extends StatelessWidget {
  const PickerField({
    super.key,
    required this.label,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
    this.startAt,
  });

  final String label;
  final List<T> values;
  final T? selected;
  final String Function(T value) labelOf;
  final ValueChanged<T> onSelected;

  /// The value the list opens on when none is picked yet.
  final T? startAt;

  Future<void> _pick(BuildContext context) async {
    final picked = await showDialog<T>(
      context: context,
      barrierColor: Colors.transparent,
      builder: (_) => _PickerList(
        label: label,
        values: values,
        selected: selected,
        startAt: selected ?? startAt,
        labelOf: labelOf,
      ),
    );
    if (picked != null) onSelected(picked);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final value = switch (selected) {
      final selected? => labelOf(selected),
      null => '',
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: compact ? 3 : 4,
      children: [
        ExcludeSemantics(child: FieldLabel(label)),
        Semantics(
          button: true,
          label: label,
          value: value,
          excludeSemantics: true,
          onTap: () => _pick(context),
          child: Material(
            color: tokens.raised,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(CymbraMetrics.entry),
              side: BorderSide(color: tokens.mutedText),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _pick(context),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: compact ? 48 : 58),
                child: Padding(
                  padding: const EdgeInsets.only(left: 16, right: 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.type.text(
                            compact ? TextSize.s16 : TextSize.s18,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.expand_more,
                        size: 22,
                        color: tokens.mutedText,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PickerList<T> extends StatefulWidget {
  const _PickerList({
    required this.label,
    required this.values,
    required this.selected,
    required this.startAt,
    required this.labelOf,
  });

  final String label;
  final List<T> values;
  final T? selected;
  final T? startAt;
  final String Function(T value) labelOf;

  @override
  State<_PickerList<T>> createState() => _PickerListState<T>();
}

class _PickerListState<T> extends State<_PickerList<T>> {
  static const double _row = 48;

  // Two rows above the starting value, so it is clear that the list goes on.
  late final _scroll = ScrollController(
    initialScrollOffset: switch (widget.startAt) {
      final start? =>
        (widget.values.indexOf(start) - 2).clamp(0, widget.values.length) *
            _row,
      null => 0,
    },
  );

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Dialog(
      backgroundColor: tokens.raised,
      child: Semantics(
        label: widget.label,
        explicitChildNodes: true,
        child: SizedBox(
          width: 240,
          child: ListView.builder(
            controller: _scroll,
            shrinkWrap: true,
            itemExtent: _row,
            itemCount: widget.values.length,
            itemBuilder: (context, index) {
              final value = widget.values[index];
              final current = value == widget.selected;
              return Semantics(
                button: true,
                selected: current,
                child: InkWell(
                  onTap: () => Navigator.pop(context, value),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.labelOf(value),
                            style: context.type.text(
                              TextSize.s16,
                              weight: FontWeight.w600,
                              color: current ? tokens.accent : tokens.text,
                            ),
                          ),
                        ),
                        if (current) Icon(Icons.check, color: tokens.accent),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
