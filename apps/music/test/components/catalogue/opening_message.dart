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
import 'package:music/components/opening_message.dart';

import 'catalogue_entry.dart';

final openingMessageSamples = CatalogueEntry(
  'opening_message',
  (context) => [
    CatalogueSection('OpeningMessage', [
      const OpeningMessage(
        title: 'Joue Do#\npour commencer',
        text: 'Ou touche le bouton lecture, en haut.',
        best: (label: 'Ton meilleur score', value: '45 %', fraction: .45),
        actions: [
          ElevatedButton(
            onPressed: nothing,
            child: Text('Modifier les réglages'),
          ),
        ],
      ),
      const OpeningMessage(
        title: 'Frappe pour commencer',
        text: 'Crash et grosse caisse ensemble, ou touche lecture.',
        onCard: true,
        actions: [
          ElevatedButton(
            onPressed: nothing,
            child: Text('Modifier les réglages'),
          ),
        ],
      ),
    ]),
  ],
);
