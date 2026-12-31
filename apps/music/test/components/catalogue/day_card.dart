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
import 'package:music/components/day_card.dart';
import 'package:music/theme/cymbra_metrics.dart';

import 'catalogue_entry.dart';

final dayCardSamples = CatalogueEntry(
  'day_card',
  (context) => [
    for (final done in const [0, 1, 2])
      SizedBox(
        width: 360,
        height: context.metrics.compact ? 168 : 326,
        child: DayCard(
          title: 'Aujourd’hui',
          done: done,
          goal: 2,
          count: '$done sur 2',
          goalLabel: 'Objectif du jour : $done sur 2. Le changer',
          onGoal: nothing,
          rows: [
            for (final (i, (icon, kind, title)) in const [
              (Icons.menu_book, 'Leçon', 'La noire et la blanche'),
              (Icons.music_note, 'Morceau', 'Arabesque n° 1'),
              (Icons.replay, 'Révision', 'Fa et sol'),
            ].indexed)
              DayActivityRow(
                icon: icon,
                kind: kind,
                title: title,
                shortTitle: title,
                label: '$kind, $title',
                done: i < done,
                current: done < 2 && i == done,
                onPressed: nothing,
              ),
          ],
        ),
      ),
  ],
);
