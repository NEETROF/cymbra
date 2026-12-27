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
import 'package:music/components/form_dialog.dart';
import 'package:music/components/form_window.dart';
import 'package:music/components/window_rows.dart';
import 'package:music/theme/cymbra_tokens.dart';

import 'catalogue_entry.dart';

final windowRowsSamples = CatalogueEntry(
  'window_rows',
  (context) => [
    ColoredBox(
      color: context.tokens.scrim,
      child: Center(
        child: FormWindow(
          title: 'Ajouter à une collection',
          text: 'Menuet en sol',
          width: 560,
          phoneWidth: 520,
          actions: const [
            OutlinedButton(onPressed: nothing, child: Text('Annuler')),
            FilledButton(onPressed: nothing, child: Text('Enregistrer')),
          ],
          children: [
            const WindowRow(
              icon: Icons.folder_outlined,
              title: 'Concert de juin',
              text: '3 partitions',
              ticked: true,
              onTap: nothing,
            ),
            WindowAnswers(
              answers: const {1: 'Droits d’auteur', 2: 'Autre'},
              selected: 1,
              onSelected: (_) {},
            ),
            const ErrorLine('Ce nom est déjà pris.'),
          ],
        ),
      ),
    ),
  ],
);
