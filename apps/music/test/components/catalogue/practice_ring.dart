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
import 'package:music/components/practice_ring.dart';

import 'catalogue_entry.dart';

final practiceRingSamples = CatalogueEntry('practice_ring', (context) {
  const steps = [0.0, 1 / 3, .8, 1.0];
  return [
    CatalogueSection('PracticeDial', [
      for (final value in steps)
        SizedBox.square(
          dimension: 44,
          child: Center(child: PracticeDial(value: value)),
        ),
    ]),
    CatalogueSection('PracticeRing', [
      for (final value in steps) PracticeRing(value: value),
    ]),
    CatalogueSection('PracticeBubble', [
      SizedBox(
        width: PracticeBubble.widthOf(context),
        child: PracticeBubble(
          title: 'Séance du jour',
          text:
              'Joue ce morceau 3 minutes aujourd’hui, ou jusqu’au bout. '
              'Sans compter les pauses.',
          state: 'Encore 2 minutes',
          close: 'Fermer',
          onClose: nothing,
        ),
      ),
      SizedBox(
        width: PracticeBubble.widthOf(context),
        child: PracticeBubble(
          title: 'Séance du jour',
          text:
              'Ce morceau compte déjà pour aujourd’hui. '
              'Tu peux continuer à le jouer.',
          state: 'Morceau fait',
          done: true,
          close: 'Fermer',
          onClose: nothing,
        ),
      ),
    ]),
  ];
});
