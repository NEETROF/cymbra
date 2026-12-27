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

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'buttons.dart';
import 'opening_message.dart';

/// What to do now that a piece is ready, on one row at the foot of its sheet:
/// a title over a sentence, then the actions at the end.
///
/// Where the row is too narrow, it gives up in this order: the long sentence,
/// the sentence, the words of the secondary action, the single line of the
/// title, and last the words of the main action.
///
/// Drawings: `Refonte-ouverture-portee-*`.
class OpeningStrip extends StatelessWidget {
  const OpeningStrip({
    super.key,
    required this.title,
    required this.sentences,
    required this.actions,
    this.onCard = false,
  });

  final String title;

  /// The same thing said shorter and shorter: the first that fits is shown.
  final List<String> sentences;
  final List<OpeningAction> actions;

  /// On a card over the music, where the secondary action is opaque.
  final bool onCard;

  /// Largest text the row takes; past it, it would eat the music.
  static const double _largestText = 1.3;

  /// The height the sheet keeps free for this row.
  static double heightOf(BuildContext context) =>
      (context.metrics.compact ? 48 : 72) *
      (MediaQuery.textScalerOf(context).scale(16) / 16).clamp(1, _largestText);

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: _largestText,
    child: ButtonScale(
      size: ButtonSize.strip,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final row = _row(context, constraints);
          if (!onCard) return row;
          final color = WidgetStatePropertyAll(context.tokens.raised);
          return ElevatedButtonTheme(
            data: ElevatedButtonThemeData(
              style: Theme.of(
                context,
              ).elevatedButtonTheme.style!.copyWith(backgroundColor: color),
            ),
            child: row,
          );
        },
      ),
    ),
  );

  Widget _row(BuildContext context, BoxConstraints constraints) {
    final compact = context.metrics.compact;
    final gap = compact ? Gaps.md : Gaps.xl;
    final titleStyle = context.type.title(
      compact ? TitleSize.s17 : TitleSize.s25,
    );
    final textStyle = context.type.muted(compact ? TextSize.s13 : TextSize.s16);
    final titleSize = _sizeOf(context, title, titleStyle);

    // The words of an action go before the title is cut in two.
    var bare = 0;
    double room() =>
        constraints.maxWidth -
        gap -
        Gaps.sm * (actions.length - 1) -
        [
          for (final (i, action) in actions.indexed)
            _widthOf(context, action, bare: i >= actions.length - bare),
        ].fold(0.0, (a, b) => a + b);
    if (room() < titleSize.width) {
      bare = actions.where((a) => !a.main).length;
      final halfTitle = titleSize.width * (compact ? .5 : .6);
      if (room() < halfTitle) bare = actions.length;
    }
    final width = room();
    final onOneLine = titleSize.width <= width;
    String? sentence;
    if (onOneLine) {
      for (final candidate in sentences) {
        final size = _sizeOf(context, candidate, textStyle);
        if (size.width <= width &&
            titleSize.height + size.height <= constraints.maxHeight) {
          sentence = candidate;
          break;
        }
      }
    }
    final heading = Semantics(
      header: true,
      child: Text(
        title,
        style: onOneLine
            ? titleStyle
            : context.type
                  .title(compact ? TitleSize.s14 : TitleSize.s20)
                  .copyWith(height: 1.2),
      ),
    );
    return Row(
      children: [
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: onOneLine
                    ? double.infinity
                    : width.clamp(titleSize.width * .5, double.infinity),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  heading,
                  if (sentence != null) Text(sentence, style: textStyle),
                ],
              ),
            ),
          ),
        ),
        SizedBox(width: gap),
        for (final (i, action) in actions.indexed) ...[
          if (i > 0) const SizedBox(width: Gaps.sm),
          action.button(
            bare: i >= actions.length - bare ? _bareSize(context) : null,
          ),
        ],
      ],
    );
  }

  static Size _bareSize(BuildContext context) {
    final (height, _) = ButtonSize.strip.of(context.metrics);
    return Size(math.max(height, CymbraMetrics.touch), height);
  }

  static Size _sizeOf(BuildContext context, String text, TextStyle? style) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final size = painter.size;
    painter.dispose();
    // Rounded up: the text is laid out in whole pixels.
    return Size(size.width.ceilToDouble() + 1, size.height);
  }

  /// What the button of [action] takes, read from the theme that draws it.
  static double _widthOf(
    BuildContext context,
    OpeningAction action, {
    required bool bare,
  }) {
    const none = <WidgetState>{};
    final style = Theme.of(context).filledButtonTheme.style!;
    final icon = style.iconSize!.resolve(none)!;
    if (bare) return _bareSize(context).width;
    return style.padding!.resolve(none)!.horizontal +
        icon +
        Gaps.sm +
        _sizeOf(context, action.label, style.textStyle!.resolve(none)).width;
  }
}
