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
import 'package:music/components/opening_staff.dart';
import 'package:music/components/piece_card.dart';
import 'package:music/theme/cymbra_metrics.dart';
import 'package:music/theme/cymbra_tokens.dart';

import 'catalogue_entry.dart';

final pieceCardSamples = CatalogueEntry(
  'piece_card',
  (context) => [
    CatalogueSection('PieceCard with a DiscButton, OpeningStaff', [
      for (final (drums, notes) in const [
        (false, '1 G2 1 3/4 D5/4 G4/8 A4/8 B4/8 C5/8 | D5/4 G4/4 G4/4'),
        (
          true,
          '1 P 0 4/4 G5x/8 G5x/8 C5+G5x/8 G5x/8 G5x/8 G5x/8 C5+G5x/8 '
              'G5o/8 & F4/4 r/4 F4/4 r/4',
        ),
      ])
        SizedBox(
          width: context.metrics.compact ? 368 : 247,
          height: PieceCard.heightOf(context),
          child: PieceCard(
            openingNotes: notes,
            drums: drums,
            title: drums ? 'Rock basique' : 'Menuet en sol',
            subtitle: drums ? 'Cymbra' : 'Christian Petzold',
            level: drums ? 1 : 2,
            levelLabel: drums ? 'Débutant' : 'Intermédiaire',
            selected: drums,
            onPressed: nothing,
            corner: DiscButton(
              icon: Icons.play_arrow,
              label: 'Écouter un extrait',
              onPressed: nothing,
              behind: drums ? context.tokens.raised : null,
            ),
          ),
        ),
      const CatalogueBox(
        OpeningStaff(openingNotes: null, drums: false, timeSignature: '4/4'),
      ),
    ]),
  ],
);
