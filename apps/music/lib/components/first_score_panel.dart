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
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'cards.dart';
import 'opening_staff.dart';

/// The score from which a piece counts as passed.
const _passed = 60;

/// What the player just did, on a sheet of ivory paper: the piece, the score in
/// large, the first notes.
///
/// Drawings: `Refonte-invitation-*`, `Refonte-batterie-invitation-*`.
class FirstScorePanel extends StatelessWidget {
  const FirstScorePanel({
    super.key,
    required this.title,
    required this.score,
    required this.drums,
    this.openingNotes,
  });

  final String title;

  /// From 0 to 100.
  final double score;
  final bool drums;
  final String? openingNotes;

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
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final percent = NumberFormat.percentPattern(
      l10n.localeName,
    ).format(score.round() / 100);
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        final texts = [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.type.title(compact ? TitleSize.s24 : TitleSize.s40),
          ),
          Text(
            l10n.firstRunPiece,
            style: context.type.muted(
              compact ? TextSize.s14 : TextSize.s20,
              weight: FontWeight.w500,
            ),
          ),
          Text(
            percent,
            style: context.type.title(
              compact ? TitleSize.s72 : TitleSize.s150,
              color: context.tokens.accent,
              height: 1.2,
            ),
          ),
        ];
        final staff = OpeningStaff(
          openingNotes: openingNotes,
          drums: drums,
          title: title,
          space: compact ? 9 : 17,
          radius: 0,
        );
        return Padding(
          padding: EdgeInsets.fromLTRB(
            compact ? 22 : 44,
            compact ? 20 : 45,
            0,
            compact ? 18 : 44,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...texts,
              // The staff keeps its place whatever the height leaves around it.
              Expanded(
                child: Align(
                  alignment: Alignment(-1, compact ? -.45 : -.2),
                  child: Transform.translate(
                    offset: Offset(compact ? -16 : -28, 0),
                    child: SizedBox(
                      height: compact ? 150 : (height * .3).clamp(160, 260),
                      width: double.infinity,
                      child: staff,
                    ),
                  ),
                ),
              ),
              if (score.round() >= _passed)
                Text(
                  compact ? l10n.firstRunPassedShort : l10n.firstRunPassed,
                  style: context.type.text(
                    compact ? TextSize.s15 : TextSize.s20,
                    weight: FontWeight.w700,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
