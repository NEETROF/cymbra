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

import '../painters/smufl.dart';
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'buttons.dart';
import 'cards.dart';
import 'chips.dart';
import 'text_height.dart';

/// Nothing to show yet: a silent bar on paper, what is missing, and what to do.
///
/// Drawings: `Refonte-etat-mes-vide-*`, `Refonte-etat-aucun-*`,
/// `Refonte-scores-vide-*`.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.text,
    this.actions = const [],
    this.small = false,
    this.staffAt = .3,
  });

  final String title;
  final String text;
  final List<Widget> actions;

  /// For a panel that shares the screen with something else.
  final bool small;

  /// Where the staff is on the sheet, from 0 at the top to 1.
  final double staffAt;

  TextStyle _titleStyle(BuildContext context) => context.type.title(
    context.metrics.compact
        ? TitleSize.s20
        : small
        ? TitleSize.s36
        : TitleSize.s46,
  );

  TextStyle _textStyle(BuildContext context) => context.type.muted(
    context.metrics.compact ? TextSize.s14 : TextSize.s18,
    weight: FontWeight.w500,
  );

  /// The lowest panel of this [width] that shows everything without scrolling,
  /// its only action being a button with an icon that says [action].
  double heightFor(
    BuildContext context,
    double width, {
    required String action,
  }) {
    final compact = context.metrics.compact;
    final space = compact ? 5.0 : 10.0;
    final inside = width - 2 * Gaps.lg;
    final (button, label) = (compact ? ButtonSize.medium : ButtonSize.large).of(
      context.metrics,
    );
    final content =
        space * 5.2 +
        (compact ? 7 : 12) +
        textHeightIn(context, title, _titleStyle(context), inside) +
        textHeightIn(context, text, _textStyle(context), inside) +
        (compact ? 10 : 19) +
        math.max(
          button,
          textHeightIn(
            context,
            action,
            context.type.text(label, weight: FontWeight.w700),
            // Its margins, its icon and the gap between them.
            inside - (compact ? 60 : 80),
          ),
        ) +
        Gaps.lg;
    // Above the staff: a share of the height, and at least a small gap.
    return math.max(content + Gaps.sm, (content - space * 2.6) / (1 - staffAt));
  }

  @override
  Widget build(BuildContext context) => PaperSurface(
    child: LayoutBuilder(
      builder: (context, constraints) {
        final compact = context.metrics.compact;
        final space = compact ? 5.0 : 10.0;
        final staffCentre = constraints.maxHeight * staffAt;
        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: staffCentre.isFinite
                    ? (staffCentre - space * 2.6).clamp(Gaps.sm, 400)
                    : Gaps.xxl,
              ),
              ExcludeSemantics(
                child: SizedBox(
                  height: space * 5.2,
                  child: CustomPaint(
                    painter: _RestStaffPainter(
                      line: CymbraTokens.staffLine,
                      rest: context.tokens.accent,
                      space: space,
                      margin: compact ? 16 : 44,
                    ),
                  ),
                ),
              ),
              SizedBox(height: compact ? 7 : 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Gaps.lg),
                child: Column(
                  children: [
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: _titleStyle(context),
                    ),
                    Text(
                      text,
                      textAlign: TextAlign.center,
                      style: _textStyle(context),
                    ),
                    if (actions.isNotEmpty) ...[
                      SizedBox(height: compact ? 10 : 19),
                      ButtonScale(
                        size: compact ? ButtonSize.medium : ButtonSize.large,
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          spacing: compact ? 8 : 14,
                          runSpacing: 8,
                          children: actions,
                        ),
                      ),
                    ],
                    const SizedBox(height: Gaps.lg),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

/// Five lines and one rest, the lines stopping short of it.
class _RestStaffPainter extends CustomPainter {
  const _RestStaffPainter({
    required this.line,
    required this.rest,
    required this.space,
    required this.margin,
  });

  final Color line;
  final Color rest;
  final double space;
  final double margin;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = Offset(size.width / 2, size.height / 2);
    final paint = Paint()
      ..color = line
      ..strokeWidth = 1.2;
    final gap = space * 2.4;
    for (var i = -2; i <= 2; i++) {
      final y = centre.dy + i * space;
      canvas
        ..drawLine(Offset(margin, y), Offset(centre.dx - gap, y), paint)
        ..drawLine(
          Offset(centre.dx + gap, y),
          Offset(size.width - margin, y),
          paint,
        );
    }
    Smufl.draw(
      canvas,
      Smufl.restQuarter,
      centre.dx,
      centre.dy,
      space * 1.15,
      rest,
      centerX: true,
    );
  }

  @override
  bool shouldRepaint(_RestStaffPainter old) =>
      old.line != line ||
      old.rest != rest ||
      old.space != space ||
      old.margin != margin;
}

/// Something did not work, said at the top of what still does.
///
/// Drawings: `Refonte-etat-panne-*`, `Refonte-etat-hors-*`.
class NoticeBanner extends StatelessWidget {
  const NoticeBanner({
    super.key,
    required this.title,
    required this.text,
    required this.icon,
    this.action,
  });

  final String title;
  final String text;
  final IconData icon;

  /// Usually "try again".
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Card(
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 14 : 28,
            vertical: compact ? 14 : 24,
          ),
          child: Row(
            spacing: compact ? 14 : 24,
            children: [
              CircleAvatar(
                radius: compact ? 20 : 28,
                backgroundColor: tokens.raised,
                child: Icon(
                  icon,
                  size: compact ? 22 : 30,
                  color: StatusTone.warning.colorIn(tokens),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: compact ? 2 : 4,
                  children: [
                    Text(
                      title,
                      style: context.type.title(
                        compact ? TitleSize.s17 : TitleSize.s26,
                      ),
                    ),
                    Text(
                      text,
                      style: context.type.muted(
                        compact ? TextSize.s13 : TextSize.s17,
                      ),
                    ),
                  ],
                ),
              ),
              ?action,
            ],
          ),
        ),
      ),
    );
  }
}
