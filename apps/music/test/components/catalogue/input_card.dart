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
import 'package:music/components/input_card.dart';
import 'package:music/theme/cymbra_metrics.dart';

import 'catalogue_entry.dart';

final inputCardSamples = CatalogueEntry('input_card', (context) {
  final compact = context.metrics.compact;
  return [
    CatalogueSection('InputCard, MicrophoneCard', [
      SizedBox(
        width: compact ? 860 : 1300,
        height: compact ? 250 : 560,
        child: const Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Gaps.xl,
          children: [
            Expanded(
              child: InputCard(
                microphone: false,
                title: 'Par un câble',
                kind: 'Piano numérique ou clavier',
                text: 'Relié en USB à cet appareil.',
                status: 'Aucun clavier relié',
                selected: false,
                onTap: nothing,
              ),
            ),
            Expanded(
              child: InputCard(
                microphone: true,
                title: 'Par le micro',
                kind: 'Piano acoustique',
                text: 'Pose l’appareil près du piano.',
                status: 'Délai à mesurer, une seule fois',
                selected: true,
                onTap: nothing,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(
        width: 640,
        child: Column(
          spacing: Gaps.sm,
          children: [
            MicrophoneCard(
              icon: Icons.mic_rounded,
              title: 'Micro intégré',
              detail: 'Conseillé',
              selected: true,
              onTap: nothing,
            ),
            MicrophoneCard(
              icon: Icons.headphones_rounded,
              title: 'Micro sans fil',
              detail: 'Trop lent pour être utilisé',
              selected: false,
              onTap: null,
            ),
          ],
        ),
      ),
    ]),
  ];
});
