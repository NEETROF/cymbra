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
import 'package:music/components/opening_bar.dart';
import 'package:music/components/opening_message.dart';
import 'package:music/components/opening_strip.dart';

import 'catalogue_entry.dart';

final openingMessageSamples = CatalogueEntry(
  'opening_message',
  (context) => [
    CatalogueSection('OpeningMessage', [
      const OpeningMessage(
        title: 'Frappe pour commencer',
        text: 'Caisse claire, ou touche lecture.',
        best: (label: 'Ton meilleur score', value: '45 %', fraction: .45),
        actions: [
          OpeningAction(
            icon: Icons.tune,
            label: 'Modifier les réglages',
            onPressed: nothing,
          ),
        ],
      ),
      const OpeningMessage(
        title: 'Frappe pour commencer',
        text: 'Crash et grosse caisse ensemble, ou touche lecture.',
        actions: [
          OpeningAction(
            icon: Icons.tune,
            label: 'Modifier les réglages',
            onPressed: nothing,
          ),
        ],
      ),
    ]),
    CatalogueSection('OpeningStrip, at the foot of a sheet', [
      for (final width in [880.0, 520.0, 380.0])
        SizedBox(
          width: width,
          height: OpeningStrip.heightOf(context),
          child: const OpeningStrip(
            title: 'Branche ton clavier',
            sentences: [
              'Le morceau démarre à ta première note.',
              'Puis joue ta première note.',
            ],
            actions: [
              OpeningAction(
                icon: Icons.piano,
                label: 'Jouer sur l’écran',
                onPressed: nothing,
                main: true,
              ),
              OpeningAction(icon: Icons.usb, label: 'Aide', onPressed: nothing),
            ],
          ),
        ),
    ]),
    CatalogueSection('OpeningBar, at the top of the falling notes', [
      const SizedBox(
        width: 960,
        height: 112,
        child: OpeningBar(
          atTop: true,
          child: OpeningStrip(
            onCard: true,
            title: 'Joue Do# pour commencer',
            sentences: ['Ton meilleur score : 45 %'],
            actions: [
              OpeningAction(
                icon: Icons.tune,
                label: 'Modifier les réglages',
                onPressed: nothing,
              ),
            ],
          ),
        ),
      ),
    ]),
    CatalogueSection('OpeningBar, at the bottom of the screen', [
      for (final width in [960.0, 600.0])
        SizedBox(
          width: width,
          height: OpeningBar.reachOf(context),
          child: const OpeningBar(
            child: OpeningStrip(
              onCard: true,
              title: 'Frappe pour commencer',
              sentences: [
                'Caisse claire et charley ensemble, ou touche lecture.',
                'Ou touche le bouton lecture.',
              ],
              actions: [
                OpeningAction(
                  icon: Icons.tune,
                  label: 'Modifier les réglages',
                  onPressed: nothing,
                ),
              ],
            ),
          ),
        ),
    ]),
  ],
);
