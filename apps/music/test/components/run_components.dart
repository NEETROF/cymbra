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
import 'package:music/components/accent_pill.dart';
import 'package:music/components/announcement_dialog.dart';
import 'package:music/components/cards.dart';
import 'package:music/components/hero_figure.dart';
import 'package:music/components/link_card.dart';
import 'package:music/components/measure_overview.dart';
import 'package:music/components/meter_row.dart';
import 'package:music/components/mistake_pictures.dart';
import 'package:music/components/mistake_signs.dart';
import 'package:music/components/panel.dart';
import 'package:music/components/star_rating.dart';
import 'package:music/components/stroke_timing.dart';
import 'package:music/components/verdict_bar.dart';
import 'package:music/state/drum_kit.dart';
import 'package:music/state/run_review.dart';
import 'package:music/theme/cymbra_metrics.dart';
import 'package:music/theme/cymbra_tokens.dart';

/// The components of the end of a piece and of the mistake review, for the
/// catalogue.
class RunComponents extends StatelessWidget {
  const RunComponents({super.key});

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: Gaps.xl,
    runSpacing: Gaps.xl,
    children: [
      _box(376, null, const HeroFigure(text: '91 %')),
      _box(
        376,
        null,
        const VerdictBar(
          perfect: (119, 'parfaites'),
          good: (69, 'bonnes'),
          off: (9, 'en retard'),
          missed: (7, 'manquées'),
        ),
      ),
      _box(
        376,
        null,
        const MeterRow(
          label: 'Rythme',
          value: .88,
          text: '88 %',
          note: '15 ms de retard en moyenne',
        ),
      ),
      _box(
        182,
        null,
        const PartialScoreTile(
          label: 'Sans M’attendre',
          score: '88 %',
          where: 'mes. 1 à 16',
          detail: '15 ms de retard',
        ),
      ),
      _box(110, null, const FigureLabel(figure: '97 %', label: 'Notes justes')),
      _box(
        240,
        null,
        const LinkCard(
          icon: Icons.emoji_events_outlined,
          label: '12e sur 48',
          action: 'Classement',
          onPressed: _nothing,
        ),
      ),
      const AccentPill(icon: Icons.stars_rounded, label: '+5 points'),
      StarRating(value: 4, labelOf: (n) => '$n', onSelected: _measure),
      const RoundButton(
        icon: Icons.play_arrow_rounded,
        tooltip: 'Écouter',
        filled: true,
        onPressed: _nothing,
      ),
      const RoundButton(
        icon: Icons.arrow_forward,
        tooltip: 'Erreur suivante',
        onPressed: _nothing,
      ),
      const RoundButton(
        icon: Icons.arrow_back,
        tooltip: 'Erreur précédente',
        onPressed: null,
      ),
      const PageButtons(
        child: WideButton(
          width: 180,
          child: OutlinedButton(
            onPressed: _nothing,
            child: Text('Rejouer le tout'),
          ),
        ),
      ),
      const MistakeLegend(
        entries: [
          (MistakeKind.missed, 'Manquée'),
          (MistakeKind.early, 'En avance'),
          (MistakeKind.late, 'En retard'),
        ],
      ),
      _box(
        760,
        null,
        const PaperSurface(
          padding: EdgeInsets.all(Gaps.lg),
          child: Column(
            spacing: Gaps.md,
            children: [
              Row(
                spacing: Gaps.sm,
                children: [
                  MeasureChip(
                    label: 'Mesures 3 et 4',
                    count: 6,
                    selected: true,
                    onPressed: _nothing,
                  ),
                  MeasureChip(
                    label: 'Mesure 8',
                    count: 2,
                    selected: false,
                    onPressed: _nothing,
                  ),
                ],
              ),
              MeasureOverview(
                notes: [9, 4, 6, 8, 6, 6, 8, 7],
                redo: [0, 0, 3, 3, 0, 1, 0, 2],
                selected: (2, 3),
                shaded: (4, 7),
                semanticLabel: 'Mesures',
                onSelected: _measure,
              ),
              MeasureOverview(
                notes: [9, 4, 6, 8, 6, 6, 8, 7],
                redo: [0, 0, 3, 3, 0, 1, 0, 2],
                selected: (2, 3),
                cells: true,
                height: 40,
                semanticLabel: 'Mesures',
                onSelected: _measure,
              ),
              StrokeTiming(
                early: 'En avance',
                onBeat: 'Pile',
                late: 'En retard',
                perfectMs: 40,
                goodMs: 90,
                rangeMs: 150,
                maxHeight: 180,
                rows: [
                  (
                    pieceId: 'kitPieceHiHat',
                    name: 'Charley',
                    offsets: [-30, -8, 4, 22, 45],
                    off: false,
                    feet: false,
                    verdict: 'Bien en place',
                    detail: '5 sur 5',
                  ),
                  (
                    pieceId: kKickPieceId,
                    name: 'Grosse caisse',
                    offsets: [48, 70, 96],
                    off: true,
                    feet: true,
                    verdict: '71 ms de retard',
                    detail: '3 sur 3',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      _box(
        300,
        110,
        const KeysPicture(
          expected: [(pitch: 74, name: 'ré')],
          played: (pitch: 76, name: 'mi'),
        ),
      ),
      _box(
        300,
        120,
        const Panel(
          padding: EdgeInsets.all(Gaps.sm),
          child: DistanceGauge.around(
            needle: .8,
            good: .12,
            value: '93 ms',
            goodLabel: 'Pile',
            otherSide: 'En avance',
          ),
        ),
      ),
      _box(
        300,
        120,
        const Panel(
          padding: EdgeInsets.all(Gaps.sm),
          child: DistanceGauge.since(
            needle: .8,
            good: .3,
            value: '810 ms',
            goodLabel: 'Vite trouvé',
          ),
        ),
      ),
      _box(
        300,
        120,
        const Panel(
          padding: EdgeInsets.all(Gaps.sm),
          child: HeldLengths(
            written: 'Écrit',
            played: 'Joué',
            ratio: .42,
            length: 'un demi-temps',
          ),
        ),
      ),
      for (final missed in [true, false])
        _box(
          110,
          110,
          KitPiecePicture(
            pieceId: missed ? kKickPieceId : 'kitPieceSnare',
            missed: missed,
          ),
        ),
      ColoredBox(
        color: context.tokens.scrim,
        child: AnnouncementDialog(
          picture: HeroFigure(
            text: '4',
            size: context.metrics.compact ? 170 : 230,
            color: context.tokens.accent,
          ),
          lead: 'Tu passes au',
          title: 'Niveau 4',
          text: '700 points gagnés depuis tes débuts.',
          actions: const [
            TextButton(onPressed: _nothing, child: Text('Voir mes points')),
            FilledButton(onPressed: _nothing, child: Text('Continuer')),
          ],
        ),
      ),
    ],
  );

  static Widget _box(double width, double? height, Widget child) =>
      SizedBox(width: width, height: height, child: child);
}

void _nothing() {}
void _measure(int _) {}
