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
import 'package:music/components/badge_seal.dart';
import 'package:music/components/badge_tile.dart';
import 'package:music/components/step_ladder.dart';
import 'package:music/theme/cymbra_metrics.dart';

import 'catalogue_entry.dart';

final badgesSamples = CatalogueEntry(
  'badges',
  (context) => [
    CatalogueSection('BadgeTile, BadgeSeal, StepLadder', [
      for (final (id, name, earned, progress) in [
        ('regular', 'Régulier I', true, null),
        ('virtuoso', 'Virtuose I', false, .6),
        ('podium', 'Podium I', false, null),
      ])
        SizedBox(
          width: 140,
          child: BadgeTile(
            seal: BadgeSeal(
              badgeId: id,
              size: context.metrics.compact ? 54 : 84,
              progress: progress,
              locked: !earned && progress == null,
            ),
            name: name,
            status: earned
                ? 'Obtenu'
                : progress == null
                ? '0 sur 1'
                : '6 sur 10',
            earned: earned,
            selected: earned,
            tag: id == 'virtuoso' ? 'Nouveau' : null,
            onPressed: nothing,
          ),
        ),
      const SizedBox(
        width: 260,
        child: StepLadder(
          steps: [
            LadderStep(
              title: '10 jours',
              state: LadderStepState.done,
              detail: 'Obtenu le 28 octobre',
            ),
            LadderStep(
              title: '50 jours',
              state: LadderStepState.current,
              detail: 'Encore 19 jours',
            ),
            LadderStep(title: '200 jours', state: LadderStepState.later),
          ],
        ),
      ),
    ]),
  ],
);
