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
import 'package:music/components/list_card.dart';
import 'package:music/components/provider_mark.dart';
import 'package:music/components/quiet_buttons.dart';

import 'catalogue_entry.dart';

final listCardSamples = CatalogueEntry(
  'list_card',
  (context) => [
    CatalogueSection('ListCard and its rows, ListNote', [
      SizedBox(
        width: 600,
        child: ListCard(
          title: 'Réglages',
          children: [
            ListChoiceRow(
              label: 'Thème',
              values: const ['Comme l’appareil', 'Clair', 'Sombre'],
              selected: 'Clair',
              labelOf: (value) => value,
              onSelected: (_) {},
            ),
            const ListRow(
              icon: Icons.link,
              label: 'Moyens de connexion',
              value: 'Google',
              onTap: nothing,
            ),
            const ListSwitchRow(
              label: 'Profil public',
              hint: 'Les autres joueurs connectés voient ton nom.',
              value: true,
              onChanged: ignore,
            ),
            const ListActionRow(
              mark: ProviderMark.google(size: 28),
              name: 'Google',
              state: 'Relié le 12 mars 2026',
              action: RowButton(
                label: 'Retirer',
                onPressed: nothing,
                outlined: true,
              ),
            ),
            const ListActionRow(
              mark: ProviderMark.icon(Icons.apple, size: 28),
              name: 'Apple',
              state: 'Pas relié',
              action: RowButton(label: 'Relier', onPressed: nothing),
            ),
            const ListCreditRow(
              name: 'Piano droit Kawai',
              author: 'FreePats',
              licence: 'CC0',
            ),
          ],
        ),
      ),
      const ListNote('Les autres sons portent leur crédit dans la page Sons.'),
    ]),
  ],
);
