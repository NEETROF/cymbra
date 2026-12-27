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

import 'package:music/components/choice_menu.dart';

import 'catalogue_entry.dart';

final choiceMenuSamples = CatalogueEntry(
  'choice_menu',
  (context) => [
    CatalogueSection('ChoiceMenu', [
      ChoiceMenu(
        semanticLabel: 'Choisir une saison',
        selected: 0,
        onSelected: (_) {},
        choices: const [
          (value: 0, label: 'Saison en cours', detail: 'encore 9 jours'),
          (value: 1, label: 'Saison du 2 nov.', detail: null),
        ],
      ),
    ]),
  ],
);
