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
import 'package:music/components/labelled_field.dart';
import 'package:music/theme/cymbra_metrics.dart';
import 'package:music/theme/cymbra_tokens.dart';

import 'catalogue_entry.dart';

final formDialogSamples = CatalogueEntry(
  'form_dialog',
  (context) => [
    Container(
      height: context.metrics.compact ? 380 : 480,
      color: context.tokens.scrim,
      child: Center(
        child: FormDialog(
          title: 'Ta date de naissance',
          text: 'Elle sert une seule fois.',
          content: PickerField(
            label: 'Mois',
            values: const ['mars'],
            selected: 'mars',
            labelOf: (value) => value,
            onSelected: (_) {},
          ),
          error: 'Le serveur ne répond pas.',
          actions: const [
            OutlinedButton(onPressed: nothing, child: Text('Annuler')),
            FilledButton(onPressed: nothing, child: Text('Continuer')),
          ],
        ),
      ),
    ),
  ],
);
