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
import 'package:music/components/big_number.dart';
import 'package:music/components/day_strip.dart';
import 'package:music/components/level_bar.dart';
import 'package:music/components/raised_box.dart';
import 'package:music/components/streak_flame.dart';
import 'package:music/theme/cymbra_metrics.dart';

import 'catalogue_entry.dart';

final streakSamples = CatalogueEntry(
  'streak',
  (context) => [
    CatalogueSection('StreakFlame, DayStrip, BigNumber, LevelBar, RaisedBox', [
      const StreakFlame(
        days: 5,
        semanticLabel: '5 jours d’affilée',
        onPressed: nothing,
      ),
      const StreakFlame(
        days: 0,
        semanticLabel: 'Pas de série',
        onPressed: nothing,
      ),
      BigNumber(
        5,
        size: context.metrics.compact ? BigNumberSize.s72 : BigNumberSize.s128,
      ),
      const SizedBox(
        width: 420,
        child: DayStrip(
          days: [
            StripDay(letter: 'S', semanticLabel: 'samedi'),
            StripDay(
              letter: 'D',
              semanticLabel: 'dimanche',
              state: StripDayState.played,
            ),
            StripDay(
              letter: 'J',
              semanticLabel: 'jeudi',
              state: StripDayState.missed,
              caption: 'manqué',
            ),
            StripDay(
              letter: 'V',
              semanticLabel: 'vendredi',
              isToday: true,
              caption: 'aujourd’hui',
            ),
          ],
        ),
      ),
      const SizedBox(width: 260, child: LevelBar(value: .2)),
      const RaisedBox(child: Text('Tu as 140 points')),
    ]),
  ],
);
