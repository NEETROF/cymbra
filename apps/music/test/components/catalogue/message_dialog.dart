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
import 'package:music/components/message_dialog.dart';
import 'package:music/theme/cymbra_tokens.dart';

import 'catalogue_entry.dart';

final messageDialogSamples = CatalogueEntry(
  'message_dialog',
  (context) => [
    ColoredBox(
      color: context.tokens.scrim,
      child: const Center(
        child: MessageDialog(
          title: 'Supprimer ton compte ?',
          text:
              'Tes scores, tes points, tes badges et tes partitions '
              'importées seront effacés pour toujours.',
          note: 'On te demandera de te reconnecter avec Google.',
          actions: [
            OutlinedButton(
              onPressed: nothing,
              child: Text('Garder mon compte'),
            ),
            DangerButton(label: 'Supprimer mon compte', onPressed: nothing),
          ],
        ),
      ),
    ),
  ],
);
