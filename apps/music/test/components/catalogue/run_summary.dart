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
import 'package:music/components/hero_figure.dart';
import 'package:music/components/link_card.dart';
import 'package:music/components/meter_row.dart';
import 'package:music/components/star_rating.dart';
import 'package:music/components/verdict_bar.dart';

import 'catalogue_entry.dart';

final runSummarySamples = CatalogueEntry(
  'run_summary',
  (context) => [
    CatalogueSection(
      'HeroFigure, VerdictBar, MeterRow, PartialScoreTile, LinkCard, StarRating',
      [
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
        _box(
          110,
          null,
          const FigureLabel(figure: '97 %', label: 'Notes justes'),
        ),
        _box(
          240,
          null,
          const LinkCard(
            icon: Icons.emoji_events_outlined,
            label: '12e sur 48',
            action: 'Classement',
            onPressed: nothing,
          ),
        ),
        StarRating(value: 4, labelOf: (n) => '$n', onSelected: _choose),
      ],
    ),
  ],
);

Widget _box(double width, double? height, Widget child) =>
    SizedBox(width: width, height: height, child: child);

void _choose(int _) {}
