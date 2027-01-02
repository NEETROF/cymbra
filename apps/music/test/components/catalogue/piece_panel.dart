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
import 'package:music/components/piece_panel.dart';
import 'package:music/components/piece_tile.dart';
import 'package:music/theme/cymbra_metrics.dart';

import 'catalogue_entry.dart';

final piecePanelSamples = CatalogueEntry(
  'piece_panel',
  (context) => [
    const CatalogueSection('PieceMark', [
      PieceMark(icon: Icons.person, label: 'Pas proposée'),
      PieceMark(
        icon: Icons.schedule,
        label: 'En attente',
        tone: PieceMarkTone.accent,
      ),
      PieceMark(
        icon: Icons.cancel_outlined,
        label: 'Refusée',
        tone: PieceMarkTone.error,
      ),
    ]),
    CatalogueSection('PiecePanel, PieceGhost', [
      for (final child in const [
        PiecePanel(
          openingNotes: _notes,
          drums: false,
          title: 'Menuet en sol',
          subtitle: 'Christian Petzold',
          facts: [
            (label: 'Niveau', value: 'Intermédiaire'),
            (label: 'Tempo', value: 'Modéré'),
          ],
          sideBySide: true,
          secondary: ElevatedButton(onPressed: nothing, child: Text('Extrait')),
          main: FilledButton(onPressed: nothing, child: Text('Jouer')),
          links: [
            QuietLink(
              icon: Icons.emoji_events_outlined,
              label: 'Classement',
              onPressed: nothing,
            ),
            QuietLink(
              icon: Icons.outlined_flag,
              label: 'Signaler',
              onPressed: nothing,
            ),
          ],
        ),
        PiecePanel(
          openingNotes: _notes,
          drums: false,
          title: 'Valse du dimanche',
          subtitle: 'Ajoutée par toi',
          facts: [
            (label: 'Niveau', value: 'Débutant'),
            (label: 'Collections', value: '10'),
          ],
          apart: QuietLink(
            icon: Icons.remove_circle_outline,
            label: 'Enlever de « Concert de juin »',
            stands: true,
            onPressed: nothing,
          ),
          main: FilledButton(onPressed: nothing, child: Text('Jouer')),
        ),
        PieceGhost(panel: true),
      ])
        SizedBox(
          width: context.metrics.compact ? 352 : 372,
          height: context.metrics.compact ? 354 : 700,
          child: child,
        ),
    ]),
  ],
);
const _notes = '1 G2 1 3/4 D5/4 G4/8 A4/8 B4/8 C5/8 | D5/4 G4/4 G4/4';
