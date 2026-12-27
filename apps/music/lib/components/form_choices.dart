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
import 'chips.dart';

/// One question of a form, above what answers it.
class FormSection extends StatelessWidget {
  const FormSection({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: context.type.text(
              compact ? TextSize.s14 : TextSize.s18,
              weight: FontWeight.w700,
            ),
          ),
        ),
        SizedBox(height: compact ? 5 : 11),
        child,
      ],
    );
  }
}

/// A few short answers side by side, of which one at most is chosen. Nothing is
/// chosen while [selected] is null.
///
/// Drawings: `Refonte-import-verifier-*`.
class SegmentedChoice<T> extends StatelessWidget {
  const SegmentedChoice({
    super.key,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
  });

  final List<T> values;
  final T? selected;
  final String Function(T value) labelOf;

  /// Null while the form cannot be changed.
  final ValueChanged<T>? onSelected;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    return Material(
      color: tokens.raised,
      borderRadius: BorderRadius.circular(CymbraMetrics.entry),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: compact ? 44 : 52),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final value in values)
                // A longer label takes more of the width, as drawn.
                Expanded(
                  flex: labelOf(value).length + 9,
                  child: _choice(context, value, tokens, compact),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _choice(
    BuildContext context,
    T value,
    CymbraTokens tokens,
    bool compact,
  ) {
    final chosen = value == selected;
    final radius = BorderRadius.circular(10);
    return Semantics(
      button: true,
      selected: chosen,
      inMutuallyExclusiveGroup: true,
      child: InkWell(
        onTap: onSelected == null ? null : () => onSelected!(value),
        borderRadius: radius,
        child: Container(
          margin: const EdgeInsets.all(4),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: chosen ? tokens.accent : null,
            borderRadius: radius,
          ),
          child: Text(
            labelOf(value),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.type.text(
              compact ? TextSize.s14 : TextSize.s16,
              weight: FontWeight.w600,
              color: chosen ? tokens.onAccent : tokens.text,
            ),
          ),
        ),
      ),
    );
  }
}

/// One answer among several that need a sentence each. Outlined once chosen.
///
/// Drawings: `Refonte-import-verifier-*`.
class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.title,
    required this.text,
    required this.selected,
    required this.onPressed,
  });

  final String title;
  final String text;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    return MergeSemantics(
      child: Semantics(
        checked: selected,
        inMutuallyExclusiveGroup: true,
        child: Material(
          color: selected ? tokens.accentSoft : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(compact ? 12 : 16),
            side: selected
                ? BorderSide(color: tokens.accent, width: 2)
                : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: compact ? 44 : 72),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 12 : 18,
                  vertical: compact ? 2 : 12,
                ),
                child: Row(
                  spacing: compact ? 12 : 16,
                  children: [
                    Container(
                      width: 22,
                      height: 22,
                      decoration: ShapeDecoration(
                        shape: CircleBorder(
                          side: BorderSide(
                            color: selected ? tokens.accent : tokens.mutedText,
                            width: selected ? 7 : 2,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: context.type.text(
                              compact ? TextSize.s14 : TextSize.s17,
                              weight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            text,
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
      ),
    );
  }
}

/// A sentence the player agrees to by ticking it.
///
/// Drawings: `Refonte-import-verifier-*`.
class AgreementCheck extends StatelessWidget {
  const AgreementCheck({
    super.key,
    required this.text,
    required this.checked,
    required this.onChanged,
  });

  final String text;
  final bool checked;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    return MergeSemantics(
      child: Semantics(
        checked: checked,
        child: InkWell(
          onTap: onChanged == null ? null : () => onChanged!(!checked),
          borderRadius: BorderRadius.circular(compact ? 12 : 16),
          child: Padding(
            padding: EdgeInsets.only(
              left: compact ? 12 : 18,
              top: compact ? 4 : 6,
              bottom: compact ? 4 : 6,
            ),
            child: Row(
              spacing: compact ? 10 : 14,
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: checked ? tokens.accent : null,
                    border: checked
                        ? null
                        : Border.all(color: tokens.mutedText, width: 2),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: checked
                      ? Icon(Icons.check, size: 18, color: tokens.onAccent)
                      : null,
                ),
                Expanded(
                  child: Text(
                    text,
                    style: context.type.text(
                      compact ? TextSize.s13 : TextSize.s15,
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

/// The one action of a form, with what may be said about it just above: a
/// [warning] before it is sent, an [error] after. While it is being sent, a
/// [progress] takes its place.
class FormAction extends StatelessWidget {
  const FormAction({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.warning,
    this.error,
    this.progress,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final String? warning;
  final String? error;

  /// What is going on, and the part done when it is known.
  final ({String label, double? value})? progress;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final height = compact ? 46.0 : 60.0;
    if (progress case final progress?) {
      return ConstrainedBox(
        constraints: BoxConstraints(minHeight: height),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: Gaps.sm,
          children: [
            Semantics(
              liveRegion: true,
              child: Text(
                progress.label,
                style: context.type.text(
                  compact ? TextSize.s14 : TextSize.s17,
                  weight: FontWeight.w600,
                ),
              ),
            ),
            LinearProgressIndicator(
              value: progress.value,
              minHeight: compact ? 8 : 12,
              borderRadius: BorderRadius.circular(12),
            ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (error case final error?)
          _FormNote(text: error, tone: StatusTone.error)
        else if (warning case final warning?)
          _FormNote(text: warning, tone: StatusTone.warning),
        SizedBox(
          height: height,
          child: FilledButton.icon(
            onPressed: onPressed,
            icon: Icon(icon),
            label: Text(label),
          ),
        ),
      ],
    );
  }
}

class _FormNote extends StatelessWidget {
  const _FormNote({required this.text, required this.tone});

  final String text;
  final StatusTone tone;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final color = tone.colorIn(context.tokens);
    return Padding(
      padding: EdgeInsets.only(bottom: compact ? 6 : 14),
      child: Semantics(
        liveRegion: true,
        child: Row(
          spacing: Gaps.sm,
          children: [
            Icon(Icons.error_outline, size: compact ? 18 : 22, color: color),
            Expanded(
              child: Text(
                text,
                style: context.type.text(
                  compact ? TextSize.s13 : TextSize.s15,
                  weight: FontWeight.w600,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
