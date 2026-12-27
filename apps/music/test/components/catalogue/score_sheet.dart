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
import 'package:music/components/score_sheet.dart';
import 'package:music/theme/cymbra_metrics.dart';

import 'catalogue_entry.dart';

final scoreSheetSamples = CatalogueEntry(
  'score_sheet',
  (context) => [
    CatalogueSection('ScoreSheet, SheetTitle, SheetField, ListenButton', [
      SizedBox(
        width: context.metrics.compact ? 430 : 660,
        height: context.metrics.compact ? 330 : 560,
        child: const ScoreSheet(
          title: SheetTitle('Valse du dimanche'),
          subtitle: SheetField(
            label: 'Compositeur (facultatif)',
            quiet: true,
            onChanged: _type,
          ),
          action: ListenButton(
            playing: false,
            tooltip: 'Écouter',
            onPressed: nothing,
          ),
          music: SizedBox(),
          facts: [('Mesures', '32'), ('Armure', '1 dièse')],
        ),
      ),
      SizedBox(
        width: context.metrics.compact ? 430 : 660,
        height: context.metrics.compact ? 330 : 560,
        child: const ScoreSheet(
          title: SheetField(
            label: 'Titre',
            error: 'Le titre est obligatoire.',
            onChanged: _type,
          ),
          subtitle: SheetField(
            label: 'Compositeur (facultatif)',
            quiet: true,
            onChanged: _type,
          ),
          action: ListenButton(
            playing: false,
            tooltip: 'Écouter',
            onPressed: nothing,
          ),
          music: SizedBox(),
          facts: [('Mesures', '32'), ('Armure', '1 dièse')],
        ),
      ),
    ]),
  ],
);

void _type(String _) {}
