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
import '../painters/notation_palette.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'cards.dart';

/// Colours of music written on the paper of the redesign, for a painter.
NotationPalette notationOnPaper(BuildContext context) {
  final paper = context.tokens.onPaper;
  return NotationPalette(
    background: paper.paper,
    ink: paper.text,
    staffLine: CymbraTokens.staffLine,
    handRight: paper.rightHand,
    handLeft: paper.leftHand,
    correct: paper.success,
    accent: paper.accent,
    playing: paper.accent,
    emphasisTint: paper.text,
    practiceWash: paper.accentSoft,
    stem: paper.text,
    barLine: paper.text,
    slur: paper.text,
    number: CymbraTokens.staffLine,
  );
}

/// A score to check before it is added: its title, its [music], and the [facts]
/// read in it.
///
/// Drawings: `Refonte-import-verifier-*`, `Refonte-partitions-debout-*`.
class ScoreSheet extends StatelessWidget {
  const ScoreSheet({
    super.key,
    required this.title,
    required this.music,
    required this.facts,
    this.subtitle,
    this.action,
  });

  /// A [SheetTitle], or a [SheetField] when the file does not say.
  final Widget title;

  /// The composer. On a phone, only a [SheetField] finds room here.
  final Widget? subtitle;
  final Widget? action;
  final Widget music;
  final List<(String, String)> facts;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final upright = context.isUpright;
    final subtitle = this.subtitle;
    // An error under a field must not move it away from its neighbours.
    final asks = compact && (title is SheetField || subtitle is SheetField);
    return PaperSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: compact
                ? EdgeInsets.fromLTRB(14, asks ? 8 : 2, 10, 4)
                : EdgeInsets.fromLTRB(28, 22, 28, upright ? 0 : 18),
            child: Row(
              crossAxisAlignment: asks
                  ? CrossAxisAlignment.start
                  : CrossAxisAlignment.center,
              spacing: Gaps.md,
              children: [
                if (compact) ...[
                  Expanded(flex: 3, child: title),
                  if (subtitle is SheetField)
                    Expanded(flex: 2, child: subtitle),
                ] else
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [title, ?subtitle],
                    ),
                  ),
                ?action,
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 4 : 12),
              child: music,
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              compact ? 14 : 28,
              compact ? 6 : (upright ? 12 : 28),
              compact ? 14 : 28,
              compact ? 22 : (upright ? 24 : 64),
            ),
            // Its own context: the colours are those of the paper, not of the page.
            child: Builder(
              builder: compact
                  ? _line
                  : upright
                  ? _spread
                  : _table,
            ),
          ),
        ],
      ),
    );
  }

  Widget _line(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 10,
    children: [
      for (final fact in facts)
        Expanded(child: _stacked(context, fact, TextSize.s13, TextSize.s13)),
    ],
  );

  /// Each as wide as its words, on the whole width.
  Widget _spread(BuildContext context) => SizedBox(
    width: double.infinity,
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: Gaps.md,
      runSpacing: Gaps.sm,
      children: [
        for (final fact in facts)
          _stacked(context, fact, TextSize.s15, TextSize.s18),
      ],
    ),
  );

  Widget _stacked(
    BuildContext context,
    (String, String) fact,
    TextSize label,
    TextSize value,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        fact.$1,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.type.muted(label),
      ),
      Text(
        fact.$2,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.type.text(value, weight: FontWeight.w700),
      ),
    ],
  );

  Widget _table(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Wrap(
      spacing: 32,
      runSpacing: 12,
      children: [
        for (final (label, value) in facts)
          Container(
            width: (constraints.maxWidth - 32) / 2,
            constraints: const BoxConstraints(minHeight: 37),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: context.tokens.line)),
            ),
            child: Row(
              spacing: Gaps.sm,
              children: [
                Text(label, style: context.type.muted(TextSize.s17)),
                Expanded(
                  child: Text(
                    value,
                    textAlign: TextAlign.end,
                    style: context.type.text(
                      TextSize.s17,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

/// Title of a [ScoreSheet], or its composer when [quiet].
class SheetTitle extends StatelessWidget {
  const SheetTitle(this.text, {super.key, this.quiet = false});

  final String text;
  final bool quiet;

  @override
  Widget build(BuildContext context) => Text(
    text,
    maxLines: quiet || context.metrics.compact ? 1 : 2,
    overflow: TextOverflow.ellipsis,
    style: quiet
        ? context.type.muted(TextSize.s18, weight: FontWeight.w500)
        : context.type.title(
            context.metrics.compact ? TitleSize.s20 : TitleSize.s36,
          ),
  );
}

/// Asks, on the paper, for what the file does not say.
class SheetField extends StatelessWidget {
  const SheetField({
    super.key,
    required this.label,
    required this.onChanged,
    this.error,
    this.quiet = false,
  });

  final String label;
  final ValueChanged<String>? onChanged;

  /// What is wrong with the field, said under it.
  final String? error;

  /// The composer, smaller than the title.
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(CymbraMetrics.entry),
      borderSide: BorderSide(color: color, width: width),
    );
    final style = quiet || compact
        ? context.type.text(compact ? TextSize.s14 : TextSize.s18)
        : context.type.title(TitleSize.s24);
    return Padding(
      padding: EdgeInsets.only(bottom: compact || quiet ? 0 : Gaps.sm),
      child: Semantics(
        label: label,
        textField: true,
        child: TextField(
          onChanged: onChanged,
          enabled: onChanged != null,
          textInputAction: TextInputAction.done,
          style: style,
          cursorColor: tokens.accent,
          decoration: InputDecoration(
            hintText: label,
            hintStyle: style.copyWith(color: tokens.mutedText),
            hintMaxLines: 1,
            isDense: true,
            contentPadding: EdgeInsets.symmetric(
              horizontal: compact ? 12 : 16,
              vertical: compact ? 12 : 9,
            ),
            errorText: error,
            errorMaxLines: 2,
            errorStyle: context.type
                .text(compact ? TextSize.s13 : TextSize.s14)
                .copyWith(color: tokens.error),
            errorBorder: border(tokens.error, 1),
            focusedErrorBorder: border(tokens.error, 2),
            enabledBorder: border(tokens.mutedText, 1),
            disabledBorder: border(tokens.line, 1),
            focusedBorder: border(tokens.accent, 2),
          ),
        ),
      ),
    );
  }
}

/// The round button that plays the score.
class ListenButton extends StatelessWidget {
  const ListenButton({
    super.key,
    required this.playing,
    required this.tooltip,
    required this.onPressed,
  });

  final bool playing;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final tokens = context.tokens;
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      style: IconButton.styleFrom(
        backgroundColor: tokens.accent,
        foregroundColor: tokens.onAccent,
        disabledBackgroundColor: tokens.raised,
        fixedSize: Size.square(compact ? 44 : 56),
      ),
      icon: Icon(
        playing ? Icons.pause : Icons.play_arrow,
        size: compact ? 26 : 32,
      ),
    );
  }
}
