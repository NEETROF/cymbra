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

import 'package:music/components/piece_card.dart';
import 'package:music/components/pill_menu.dart';

import 'catalogue_entry.dart';

final pillMenuSamples = CatalogueEntry(
  'pill_menu',
  (context) => [
    CatalogueSection('PillMenu', [
      PillMenu(
        label: 'Niveau',
        lines: [
          for (final (i, label) in const [
            'Débutant',
            'Intermédiaire',
            'Avancé',
          ].indexed)
            (
              key: null,
              leading: LevelBars(level: i + 1),
              label: label,
              onTap: nothing,
            ),
        ],
      ),
    ]),
  ],
);
