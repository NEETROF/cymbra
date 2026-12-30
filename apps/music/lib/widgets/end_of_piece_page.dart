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

import '../components/buttons.dart';
import '../components/text_height.dart';
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';

/// The end of a piece: the score on the left, what it means on the right, and what
/// to do next under it. One above the other in a narrow window.
///
/// Drawings: `Refonte-bilan-*`, `Refonte-etape-*`, `Refonte-lecon-morceau-reussi-*`.
class EndOfPiecePage extends StatelessWidget {
  const EndOfPiecePage({
    super.key,
    required this.header,
    required this.column,
    required this.card,
    required this.bar,
  });

  final Widget header;
  final Widget column;
  final Widget card;
  final Widget bar;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return Material(
      color: context.tokens.background,
      child: SafeArea(
        bottom: false,
        minimum: EdgeInsets.symmetric(horizontal: compact ? 16 : 0),
        child: LayoutBuilder(
          builder: (context, box) {
            if (box.maxWidth < (compact ? 640 : 960)) {
              return _stacked(context, header, column, card, bar);
            }
            final wide = box.maxWidth >= 1400;
            final side = compact ? 0.0 : (wide ? 36.0 : 32.0);
            return Column(
              children: [
                header,
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(width: compact ? 8 : side + 4),
                      SizedBox(
                        width: compact
                            ? math.min(240, box.maxWidth * .3)
                            : (wide ? 376 : math.min(360, box.maxWidth * .28)),
                        child: _filled(column),
                      ),
                      SizedBox(width: compact ? 22 : side + 4),
                      Expanded(
                        child: Column(
                          children: [
                            SizedBox(height: compact ? 0 : 16),
                            Expanded(child: card),
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: compact ? 66 : (wide ? 120 : 136),
                              ),
                              child: Padding(
                                padding: EdgeInsets.only(
                                  bottom: compact ? 8 : (wide ? 0 : 20),
                                ),
                                child: bar,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(width: side),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// As high as the screen, and scrolling when it does not fit.
  static Widget _filled(Widget column) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: box.maxHeight),
        child: column,
      ),
    ),
  );

  /// A narrow window: the score, then the card under it.
  Widget _stacked(
    BuildContext context,
    Widget header,
    Widget column,
    Widget card,
    Widget bar,
  ) => Column(
    children: [
      header,
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(Gaps.xl, 0, Gaps.xl, Gaps.xl),
          children: [
            column,
            const SizedBox(height: Gaps.xl),
            SizedBox(
              height: heightForText(
                context,
                context.metrics.compact ? 320 : 640,
              ),
              child: card,
            ),
          ],
        ),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Gaps.xl,
            vertical: Gaps.md,
          ),
          child: bar,
        ),
      ),
    ],
  );
}

/// The way out, the piece and how it was played.
class EndOfPieceHeader extends StatelessWidget {
  const EndOfPieceHeader({
    super.key,
    required this.title,
    required this.detail,
    required this.closeLabel,
    required this.onClose,
    this.trailing,
  });

  final String title;
  final String detail;
  final String closeLabel;
  final VoidCallback onClose;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final wide = MediaQuery.widthOf(context) >= 1400;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: compact ? 54 : (wide ? 76 : 80)),
      child: Padding(
        padding: EdgeInsets.only(
          left: compact ? 0 : 12,
          right: compact ? 0 : 36,
        ),
        child: Row(
          children: [
            Transform.translate(
              offset: Offset(compact ? -2 : 0, 0),
              child: IconButton(
                tooltip: closeLabel,
                onPressed: onClose,
                icon: const Icon(Icons.close),
              ),
            ),
            SizedBox(width: compact ? 0 : 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.title(
                        compact ? TitleSize.s16 : TitleSize.s22,
                      ),
                    ),
                  ),
                  Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.muted(
                      compact ? TextSize.s12 : TextSize.s14,
                      weight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

/// What happened, the start of the piece, and how far its score is, on paper.
class EndOfPieceWords extends StatelessWidget {
  const EndOfPieceWords({
    super.key,
    required this.title,
    required this.text,
    required this.titleSize,
    required this.opening,
    required this.score,
  });

  final String title;
  final String text;
  final TitleSize titleSize;
  final Widget opening;
  final Widget score;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final size = titleSize;
    final side = compact ? 20.0 : 44.0;
    final sentence = Text(
      text,
      style: context.type.muted(
        compact ? TextSize.s14 : TextSize.s19,
        weight: FontWeight.w500,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: compact ? 18 : 40),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: side),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: heightForText(context, compact ? 36 : 76),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: context.type.title(size, height: 1.05),
                    ),
                  ),
                ),
              ),
              SizedBox(height: compact ? 4 : 12),
              if (compact)
                // On one line: a phone has no height to spare.
                FittedBox(fit: BoxFit.scaleDown, child: sentence)
              else
                sentence,
            ],
          ),
        ),
        SizedBox(height: compact ? 6 : 20),
        Expanded(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 20),
            child: opening,
          ),
        ),
        SizedBox(height: compact ? 10 : 40),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: side),
          child: score,
        ),
        SizedBox(height: compact ? 15 : 53),
      ],
    );
  }
}

/// The name of a step under its notch on a score bar.
class ScoreStepMark extends StatelessWidget {
  const ScoreStepMark({
    super.key,
    required this.at,
    required this.label,
    required this.main,
  });

  /// From 0 to 100.
  final int at;
  final String label;

  /// Whether the page is about this step.
  final bool main;

  @override
  Widget build(BuildContext context) {
    final size = context.metrics.compact ? TextSize.s13 : TextSize.s16;
    return Align(
      alignment: Alignment(at / 50 - 1, 0),
      child: FractionalTranslation(
        // From where Align puts it to centred on its step.
        translation: Offset(at / 100 - .5, 0),
        child: Text(
          label,
          maxLines: 1,
          style: main
              ? context.type.text(
                  size,
                  weight: FontWeight.w700,
                  color: context.tokens.accent,
                )
              : context.type.muted(size, weight: FontWeight.w600),
        ),
      ),
    );
  }
}

/// The buttons at the bottom of the page, on one line when they fit.
class EndOfPieceBar extends StatelessWidget {
  const EndOfPieceBar({super.key, required this.buttons});

  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return ButtonScale(
      size: compact ? ButtonSize.medium : ButtonSize.large,
      child: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: LayoutBuilder(
          builder: (context, box) => box.maxWidth < 480
              ? OverflowBar(
                  alignment: MainAxisAlignment.end,
                  overflowAlignment: OverflowBarAlignment.end,
                  spacing: 10,
                  overflowSpacing: Gaps.sm,
                  children: buttons,
                )
              // A second line would take the height of the card.
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(spacing: compact ? 10 : 12, children: buttons),
                ),
        ),
      ),
    );
  }
}
