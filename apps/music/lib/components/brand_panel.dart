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
import '../painters/arabesque_excerpt_painter.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'cards.dart';
import 'opening_staff.dart';

/// The first two bars of the included "Groove ouvert".
const _groove =
    '1 P 0 4/4 '
    'A5x/4 C5+G5x/8 G5x/8 G5x/8 G5x/8 C5+G5x/8 G5o/8 | '
    'G5x/8 G5x/8 C5+G5x/8 G5x/8 G5x/8 G5x/8 C5+G5x/8 G5o/8 & '
    'F4/4 r/4 F4/8 F4/8 r/4 | F4/4 r/4 F4/8 F4/8 r/4';

/// The sheet of ivory paper beside a form: the name of the app, its promise,
/// and the first bars of a piece for each instrument.
///
/// Drawings: `Refonte-connexion-texte-*`, `Refonte-connexion-email-*` (left
/// part).
class BrandPanel extends StatelessWidget {
  const BrandPanel({super.key});

  @override
  Widget build(BuildContext context) => PaperSurface(
    radius: context.metrics.compact ? 18 : 30,
    // A sheet of fixed size: its large words cannot grow without end.
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Builder(builder: _content),
    ),
  );

  Widget _content(BuildContext context) {
    final compact = context.metrics.compact;
    final margin = compact ? 20.0 : 40.0;
    return Padding(
      padding: EdgeInsets.only(
        top: compact ? 17 : 39,
        bottom: compact ? 12 : 58,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: margin),
            child: Text(
              'Cymbra',
              style: context.type.title(
                compact ? TitleSize.s24 : TitleSize.s36,
              ),
            ),
          ),
          SizedBox(height: compact ? 5 : 15),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: margin),
            child: Text(
              AppLocalizations.of(context).authSlogan,
              style: context.type.title(
                compact ? TitleSize.s25 : TitleSize.s56,
                height: compact ? 28 / 25 : 58 / 56,
              ),
            ),
          ),
          Expanded(
            child: ExcludeSemantics(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 20),
                child: const _TwoStaves(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Both excerpts at the bottom of the panel, smaller when it is short.
class _TwoStaves extends StatelessWidget {
  const _TwoStaves();

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    return LayoutBuilder(
      builder: (context, constraints) {
        final (piano, drums) = compact ? (128, 106) : (222, 180);
        // The two come closer on a lower page before they get smaller.
        final spare = constraints.maxHeight - piano - drums;
        final gap = compact ? 34 : ((spare - 157) * .545).clamp(4, 76);
        final wished = (piano + gap + drums).toDouble();
        final scale = (constraints.maxHeight / wished).clamp(0.0, 1.0);
        if (scale < .3) return const SizedBox.shrink();
        return Column(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: piano * scale,
              child: CustomPaint(
                painter: ArabesqueExcerptPainter(
                  space: compact ? 4.32 : 7.8,
                  textStyle: context.type
                      .text(TextSize.s11)
                      .merge(const TextStyle(fontStyle: FontStyle.italic)),
                  colors: (
                    staff: CymbraTokens.staffLine,
                    barline: const Color(0xFF8D8478),
                    ink: tokens.text,
                    mutedInk: tokens.mutedText,
                    stem: const Color(0xFF4A4252),
                    rightHand: tokens.rightHand,
                    leftHand: tokens.leftHand,
                  ),
                ),
              ),
            ),
            SizedBox(height: gap * scale),
            SizedBox(
              height: drums * scale,
              child: OpeningStaff(
                openingNotes: _groove,
                drums: true,
                space: compact ? 11 : 20,
                radius: 0,
              ),
            ),
          ],
        );
      },
    );
  }
}
