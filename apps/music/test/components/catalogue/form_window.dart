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
import 'package:music/components/form_window.dart';
import 'package:music/components/window_blocks.dart';

import 'catalogue_entry.dart';

final formWindowSamples = CatalogueEntry(
  'form_window',
  (context) => [
    CatalogueSection(
      'FormWindow with WindowNote, WindowField, WindowChoices, WindowPicker, WindowCheck, WindowList',
      [
        FormWindow(
          title: 'Proposer ce son à tous',
          text: 'Un modérateur le vérifie avant qu’il apparaisse dans Sons.',
          width: 660,
          phoneWidth: 732,
          actions: const [
            OutlinedButton(onPressed: nothing, child: Text('Annuler')),
            FilledButton(onPressed: nothing, child: Text('Proposer')),
          ],
          side: [
            WindowField(label: 'Son nom', controller: _name),
            WindowPicker(
              label: 'Licence',
              values: const ['En citant l’auteur, CC BY'],
              selected: 'En citant l’auteur, CC BY',
              labelOf: (value) => value,
              onSelected: (_) {},
            ),
            const WindowCheck(
              label: 'J’ai le droit de distribuer ce son.',
              value: true,
              onChanged: ignore,
            ),
          ],
          children: [
            const WindowNote(
              icon: Icons.error_outline,
              title: 'Refusé : licence non précisée',
              text: 'Avis du modérateur',
              error: true,
            ),
            WindowChoices(
              choices: const [
                (value: 0, label: 'Sans condition', detail: 'CC0'),
                (value: 1, label: 'En citant l’auteur', detail: 'CC BY'),
              ],
              selected: 1,
              onSelected: (_) {},
            ),
            const WindowList(
              lines: [
                (
                  icon: Icons.schedule,
                  title: 'Piano du salon',
                  text: 'En attente d’un modérateur',
                ),
                (
                  icon: Icons.check_circle,
                  title: 'Clavecin de Lyon',
                  text: 'Accepté, disponible pour tous',
                ),
              ],
            ),
          ],
        ),
      ],
    ),
  ],
);

final _name = TextEditingController(text: 'Piano du salon');
