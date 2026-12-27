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
import 'package:music/components/form_choices.dart';
import 'package:music/theme/cymbra_metrics.dart';

import 'catalogue_entry.dart';

final formChoicesSamples = CatalogueEntry(
  'form_choices',
  (context) => [
    CatalogueSection(
      'SegmentedChoice, ChoiceTile, AgreementCheck, FormAction',
      [
        _FormColumn([
          FormSection(
            title: 'Son niveau',
            child: SegmentedChoice(
              values: const ['Débutant', 'Intermédiaire', 'Avancé'],
              selected: 'Débutant',
              labelOf: (value) => value,
              onSelected: (_) {},
            ),
          ),
          const FormSection(
            title: 'D’où vient-elle ?',
            child: Column(
              children: [
                ChoiceTile(
                  title: 'Pour mon usage personnel',
                  text: 'Privée pour toujours, jamais partagée.',
                  selected: true,
                  onPressed: nothing,
                ),
                ChoiceTile(
                  title: 'J’en suis l’auteur',
                  text: 'Tu pourras la proposer au catalogue.',
                  selected: false,
                  onPressed: nothing,
                ),
              ],
            ),
          ),
          const AgreementCheck(
            text: 'Je certifie que c’est exact.',
            checked: true,
            onChanged: ignore,
          ),
        ]),
        const _FormColumn([
          FormAction(
            label: 'Ajouter à mes partitions',
            icon: Icons.add,
            onPressed: nothing,
          ),
          FormAction(
            label: 'Ajouter les 5 partitions',
            icon: Icons.add,
            onPressed: nothing,
            warning: 'Tu peux encore en ajouter 2 pour l’instant.',
          ),
          FormAction(
            label: 'Ajouter à mes partitions',
            icon: Icons.add,
            onPressed: null,
            error: 'La partition n’a pas été ajoutée. Réessaie.',
          ),
          FormAction(
            label: '',
            icon: Icons.add,
            onPressed: null,
            progress: (label: 'Ajout de 2 sur 5', value: .4),
          ),
        ]),
      ],
    ),
  ],
);

class _FormColumn extends StatelessWidget {
  const _FormColumn(this.children);
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: context.metrics.compact ? 356 : 440,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Gaps.lg,
      children: children,
    ),
  );
}
