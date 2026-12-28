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
import 'package:music/components/ranking.dart';
import 'package:music/theme/cymbra_metrics.dart';

import 'catalogue_entry.dart';

final rankingSamples = CatalogueEntry(
  'ranking',
  (context) => [
    CatalogueSection('Podium, StandingCard', [
      SizedBox(
        width: context.metrics.compact ? 300 : 460,
        height: context.metrics.compact ? 198 : 380,
        child: Podium(
          semanticLabel: 'Les trois premiers de la saison',
          places: [
            for (final (rank, name, value) in const [
              ('1er', 'Mirabelle', '24,6 pts'),
              ('2e', 'Noam', '23,9 pts'),
              ('3e', 'Inès', '22,4 pts'),
            ])
              (
                rank: rank,
                name: name,
                value: value,
                onTap: null,
                tapHint: null,
              ),
          ],
        ),
      ),
      const SizedBox(
        width: 372,
        child: StandingCard(
          title: '34e sur 212',
          subtitle: 'Classement de la saison, jeu libre',
          hint: 'Voir les classements',
          onTap: nothing,
        ),
      ),
    ]),
    const Card(
      child: Column(
        children: [
          RankRow(
            rank: 4,
            name: 'Tom',
            initialOf: 'Tom',
            detail: '19 morceaux',
            value: '21,8 pts',
            minHeight: 52,
            onTap: nothing,
          ),
          RankRow(
            rank: 5,
            name: 'Camille (toi)',
            initialOf: 'Camille',
            detail: '16 morceaux',
            value: '21,1 pts',
            minHeight: 52,
            isPlayer: true,
          ),
          RankRow(
            rank: 6,
            name: 'Anonyme',
            detail: '13 morceaux',
            value: '18,8 pts',
            minHeight: 52,
          ),
        ],
      ),
    ),
  ],
);
