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
import 'package:music/components/pick_window.dart';
import 'package:music/theme/cymbra_tokens.dart';

import 'catalogue_entry.dart';

final pickWindowSamples = CatalogueEntry(
  'pick_window',
  (context) => [
    ColoredBox(
      color: context.tokens.scrim,
      child: Center(
        child: PickWindow(
          title: 'Ton objectif par jour',
          text: 'Les trois activités restent proposées dans tous les cas.',
          choices: [
            for (final (title, text, selected) in const [
              ('1 activité', 'Pour les jours chargés', false),
              ('2 activités', 'Pour avancer régulièrement', true),
              ('3 activités', 'Pour aller plus vite', false),
            ])
              PickRow(
                title: title,
                text: text,
                selected: selected,
                onPressed: nothing,
              ),
          ],
        ),
      ),
    ),
    ColoredBox(
      color: context.tokens.scrim,
      child: const Center(
        child: PickWindow(
          title: 'Tu as déjà joué du piano ?',
          large: true,
          choices: [
            OpenRow(
              icon: Icons.menu_book,
              title: 'Je débute',
              text: 'On commence par le do central.',
              onPressed: nothing,
            ),
          ],
        ),
      ),
    ),
  ],
);
