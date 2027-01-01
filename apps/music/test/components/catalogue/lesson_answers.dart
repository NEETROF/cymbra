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
import 'package:music/components/answer_tiles.dart';
import 'package:music/components/cards.dart';
import 'package:music/components/chips.dart';
import 'package:music/components/count_in.dart';
import 'package:music/components/facts_card.dart';
import 'package:music/components/fitted_title.dart';
import 'package:music/components/instrument_chip.dart';
import 'package:music/components/paper_actions.dart';
import 'package:music/components/step_bar.dart';
import 'package:music/theme/cymbra_metrics.dart';

import 'catalogue_entry.dart';

final lessonAnswersSamples = CatalogueEntry(
  'lesson_answers',
  (context) => [
    const CatalogueSection('StepBar (lesson, test), InstrumentChip', [
      SizedBox(
        width: 360,
        child: StepBar(
          done: 2,
          total: 7,
          look: StepLook.lesson,
          semanticLabel: 'Étape 3 sur 7',
        ),
      ),
      SizedBox(
        width: 360,
        child: StepBar(
          done: 3,
          total: 6,
          look: StepLook.test,
          semanticLabel: 'Exercice 4 sur 6',
        ),
      ),
      InstrumentChip(
        label: 'Piano connecté',
        icon: Icons.usb,
        tone: StatusTone.success,
      ),
      InstrumentChip(label: 'Aucun piano', icon: Icons.usb_off),
    ]),
    const CatalogueSection('AnswerTiles', [
      SizedBox(
        height: 92,
        child: AnswerTiles(
          answers: [
            Answer(label: 'Une réponse', onPressed: nothing),
            Answer(label: 'À faire', onPressed: nothing, tone: AnswerTone.main),
            Answer(label: 'Juste', onPressed: null, tone: AnswerTone.right),
            Answer(label: 'Fausse', onPressed: null, tone: AnswerTone.wrong),
          ],
        ),
      ),
    ]),
    const CatalogueSection('CountIn', [
      SizedBox(height: 180, child: CountIn(beats: 4, left: 2)),
    ]),
    const CatalogueSection(
      'RoundAction, FoundDisc, PaperStatement, SoftButton, DiscreetButton',
      [
        SizedBox(
          height: 200,
          child: PaperSurface(
            padding: EdgeInsets.all(Gaps.lg),
            child: Row(
              spacing: Gaps.lg,
              children: [
                RoundAction(
                  icon: Icons.arrow_back,
                  label: 'Retour',
                  onPressed: nothing,
                ),
                RoundAction(
                  icon: Icons.volume_up,
                  label: 'Écouter',
                  onPressed: nothing,
                  main: true,
                ),
                FoundDisc(label: 'do', found: true, diameter: 78),
                FoundDisc(label: 'mi', found: false, diameter: 78),
                Expanded(
                  child: PaperStatement(
                    text:
                        'La noire remplit un temps, la blanche en tient deux.',
                  ),
                ),
                SoftButton(
                  label: 'Rejouer',
                  icon: Icons.replay_rounded,
                  onPressed: nothing,
                ),
                DiscreetButton(label: 'Passer', onPressed: nothing),
              ],
            ),
          ),
        ),
      ],
    ),
    const CatalogueSection('FactsCard', [
      SizedBox(
        width: 360,
        child: FactsCard(
          title: 'Choisi par la leçon',
          facts: [('Main', 'Droite'), ('Vitesse', '50 %')],
        ),
      ),
    ]),
  ],
);
