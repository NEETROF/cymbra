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
import 'package:music/components/segmented_tabs.dart';
import 'package:music/theme/cymbra_metrics.dart';

import 'catalogue_entry.dart';

final segmentedTabsSamples = CatalogueEntry(
  'segmented_tabs',
  (context) => [
    CatalogueSection('SegmentedTabs, on the page and on a card', [
      SegmentedTabs(
        values: const ['Tout', 'Mes partitions'],
        selected: 'Tout',
        labelOf: (value) => value,
        onSelected: (_) {},
      ),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(Gaps.lg),
          child: SegmentedTabs(
            values: const ['Comme l’appareil', 'Clair', 'Sombre'],
            selected: 'Clair',
            labelOf: (value) => value,
            onSelected: (_) {},
            onCard: true,
          ),
        ),
      ),
    ]),
    const CatalogueSection('TabBar, from the theme', [
      SizedBox(
        width: 420,
        child: DefaultTabController(
          length: 3,
          child: TabBar(
            tabs: [
              Tab(text: 'Jouer'),
              Tab(text: 'Affichage'),
              Tab(text: 'Son'),
            ],
          ),
        ),
      ),
    ]),
  ],
);
