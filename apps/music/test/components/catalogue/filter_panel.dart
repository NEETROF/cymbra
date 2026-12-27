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
import 'package:music/components/chips.dart';
import 'package:music/components/filter_panel.dart';
import 'package:music/components/search_field.dart';
import 'package:music/theme/cymbra_metrics.dart';

import 'catalogue_entry.dart';

final filterPanelSamples = CatalogueEntry(
  'filter_panel',
  (context) => [
    CatalogueSection('FilterPanel, NamePanel', [
      // The filters take the whole width of a phone.
      SizedBox(
        width: context.metrics.compact ? 730 : 372,
        height: context.metrics.compact ? 354 : 700,
        child: const FilterPanel(
          title: 'Filtres',
          groups: [
            (
              label: 'Niveau',
              answers: [
                OptionChip(
                  label: 'Débutant',
                  selected: false,
                  onPressed: nothing,
                ),
                OptionChip(label: 'Avancé', selected: true, onPressed: nothing),
              ],
            ),
          ],
          clear: TextButton(onPressed: nothing, child: Text('Tout effacer')),
          apply: FilledButton(
            onPressed: nothing,
            child: Text('Voir 412 partitions'),
          ),
          onClose: nothing,
        ),
      ),
      SizedBox(
        width: context.metrics.compact ? 352 : 372,
        height: context.metrics.compact ? 354 : 700,
        child: NamePanel(
          title: 'Compositeur',
          field: SearchField(
            hint: 'Nom du compositeur',
            clearLabel: 'Effacer',
            query: 'sch',
            onChanged: (_) {},
            onCard: true,
          ),
          onBack: nothing,
          names: [
            NameLine(
              name: 'Robert Schumann',
              match: TextRange(start: 7, end: 10),
              onTap: nothing,
            ),
          ],
        ),
      ),
    ]),
  ],
);
