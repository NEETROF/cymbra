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
import 'package:music/components/sign_bubble.dart';
import 'package:music/theme/cymbra_metrics.dart';
import 'package:music/theme/cymbra_tokens.dart';

import 'catalogue_entry.dart';

final signBubbleSamples = CatalogueEntry('sign_bubble', (context) {
  Widget bubble({required bool heard}) => SizedBox(
    width: SignBubble.widthOf(context),
    child: SignBubble(
      title: 'Soupir',
      text: 'Un silence. Ne joue pas : attends sa durée, puis continue.',
      listen: 'Écouter la mesure',
      allSigns: 'Tous les signes',
      close: 'Fermer',
      onListen: heard ? () {} : null,
      onAllSigns: () {},
      onClose: () {},
    ),
  );
  return [
    CatalogueSection('SignBubble', [bubble(heard: true), bubble(heard: false)]),
    CatalogueSection('SignMarkPainter', [
      for (final under in [true, false])
        CustomPaint(
          size: const Size(110, 130),
          painter: SignMarkPainter(
            ringed: Rect.fromLTWH(
              30,
              under ? 5 : 40,
              context.metrics.compact ? 38 : 50,
              84,
            ),
            ring: context.tokens.accent,
            bubble: context.tokens.surface,
            under: under,
            gap: 14,
          ),
        ),
    ]),
  ];
});
