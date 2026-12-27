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
import 'package:music/components/cards.dart';
import 'package:music/components/kit_piece_icon.dart';
import 'package:music/components/measure_overview.dart';
import 'package:music/components/mistake_pictures.dart';
import 'package:music/components/mistake_signs.dart';
import 'package:music/components/panel.dart';
import 'package:music/components/stroke_timing.dart';
import 'package:music/state/run_review.dart';
import 'package:music/theme/cymbra_metrics.dart';

import 'catalogue_entry.dart';

final mistakeReviewSamples = CatalogueEntry(
  'mistake_review',
  (context) => [
    CatalogueSection(
      'StepButton, MistakeLegend, MeasureChip, MeasureOverview, StrokeTiming, KeysPicture, DistanceGauge, HeldLengths, KitPiecePicture',
      [
        StepButton(
          icon: Icons.arrow_forward,
          tooltip: 'Erreur suivante',
          onPressed: nothing,
        ),
        StepButton(
          icon: Icons.arrow_back,
          tooltip: 'Erreur précédente',
          onPressed: null,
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
                      onPressed: nothing,
                    ),
                    MeasureChip(
                      label: 'Mesure 8',
                      count: 2,
                      selected: false,
                      onPressed: nothing,
                    ),
                  ],
                ),
                MeasureOverview(
                  notes: [9, 4, 6, 8, 6, 6, 8, 7],
                  redo: [0, 0, 3, 3, 0, 1, 0, 2],
                  selected: (2, 3),
                  shaded: (4, 7),
                  semanticLabel: 'Mesures',
                  onSelected: _choose,
                ),
                MeasureOverview(
                  notes: [9, 4, 6, 8, 6, 6, 8, 7],
                  redo: [0, 0, 3, 3, 0, 1, 0, 2],
                  selected: (2, 3),
                  cells: true,
                  height: 40,
                  semanticLabel: 'Mesures',
                  onSelected: _choose,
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
                      shape: KitPieceShape.hiHat,
                      name: 'Charley',
                      offsets: [-30, -8, 4, 22, 45],
                      off: false,
                      feet: false,
                      verdict: 'Bien en place',
                      detail: '5 sur 5',
                    ),
                    (
                      shape: KitPieceShape.kick,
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
              shape: missed ? KitPieceShape.kick : KitPieceShape.snare,
              missed: missed,
            ),
          ),
      ],
    ),
  ],
);

Widget _box(double width, double? height, Widget child) =>
    SizedBox(width: width, height: height, child: child);

void _choose(int _) {}
