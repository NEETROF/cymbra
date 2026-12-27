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
import 'package:music/components/piece_row.dart';
import 'package:music/components/piece_tile.dart';
import 'package:music/theme/cymbra_metrics.dart';

import 'catalogue_entry.dart';

final pieceTileSamples = CatalogueEntry(
  'piece_tile',
  (context) => [
    CatalogueSection('PieceTile', [
      SizedBox(
        width: context.metrics.compact ? 242 : 340,
        height:
            (context.metrics.compact ? 76 : 206) +
            PieceTile.wordsHeight(context),
        child: const PieceTile(
          openingNotes: _notes,
          drums: false,
          title: 'Menuet en sol',
          subtitle: 'Intermédiaire',
          playLabel: 'Jouer Menuet en sol',
          onPlay: nothing,
        ),
      ),
    ]),
    CatalogueSection('PieceTile, in a row of four', [
      SizedBox(
        width: context.metrics.compact ? 242 : 315,
        height:
            (context.metrics.compact ? 76 : 222) +
            PieceTile.wordsHeight(context),
        child: const PieceTile(
          small: true,
          openingNotes: _notes,
          drums: false,
          title: 'Menuet en sol',
          subtitle: 'Bach',
          playLabel: 'Jouer Menuet en sol',
          onPlay: nothing,
        ),
      ),
    ]),
    CatalogueSection('PieceRow', [
      const SizedBox(
        width: 300,
        child: PieceRow(
          openingNotes: _notes,
          drums: false,
          title: 'Menuet en sol',
          subtitle: 'Bach',
          playLabel: 'Jouer Menuet en sol',
          onPlay: nothing,
        ),
      ),
    ]),
  ],
);
const _notes = '1 G2 1 3/4 D5/4 G4/8 A4/8 B4/8 C5/8 | D5/4 G4/4 G4/4';
