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
import 'package:music/components/buttons.dart';
import 'package:music/theme/app_theme.dart';

import 'catalogue_entry.dart';

final buttonsSamples = CatalogueEntry(
  'buttons',
  (context) => [
    CatalogueSection(
      'Buttons, from the theme: main, secondary, neutral, quiet',
      [
        FilledButton.icon(
          onPressed: nothing,
          icon: const Icon(Icons.play_arrow),
          label: const Text('Reprendre'),
        ),
        const ElevatedButton(onPressed: nothing, child: Text('Continuer')),
        const OutlinedButton(onPressed: nothing, child: Text('Toute la pièce')),
        const TextButton(onPressed: nothing, child: Text('Tout effacer')),
        const FilledButton(onPressed: null, child: Text('Indisponible')),
      ],
    ),
    const CatalogueSection('Button sizes, DangerButton, QuietButton', [
      ButtonScale(
        size: ButtonSize.small,
        child: FilledButton(onPressed: nothing, child: Text('Petit')),
      ),
      ButtonScale(
        size: ButtonSize.large,
        child: FilledButton(onPressed: nothing, child: Text('Grand')),
      ),
      DangerButton(label: 'Supprimer', onPressed: nothing),
      QuietButton(label: 'Passer et explorer l’app', onPressed: nothing),
    ]),
  ],
);
