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
import 'package:music/components/notice_dialog.dart';
import 'package:music/theme/cymbra_tokens.dart';

import 'catalogue_entry.dart';

final noticeDialogSamples = CatalogueEntry(
  'notice_dialog',
  (context) => [
    ColoredBox(
      color: context.tokens.scrim,
      child: const Column(
        children: [
          NoticeDialog(
            icon: Icons.sync,
            title: 'Un instant, on envoie tout',
            text: 'Encore 3 éléments avant de te déconnecter.',
            other: OutlinedButton(onPressed: nothing, child: Text('Annuler')),
          ),
          NoticeDialog(
            title: '3 éléments ne sont pas encore envoyés',
            text:
                'Le serveur ne répond pas. Ces éléments restent sur cet appareil.',
            onClose: nothing,
            closeLabel: 'Fermer',
            other: OutlinedButton(
              onPressed: nothing,
              child: Text('Me déconnecter quand même'),
            ),
            main: FilledButton(onPressed: nothing, child: Text('Réessayer')),
          ),
        ],
      ),
    ),
  ],
);
