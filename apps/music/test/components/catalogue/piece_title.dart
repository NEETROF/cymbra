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
import 'package:music/components/piece_title.dart';
import 'package:music/theme/cymbra_type.dart';

import 'catalogue_entry.dart';

final pieceTitleSamples = CatalogueEntry(
  'piece_title',
  (context) => [
    CatalogueSection('PieceTitle', [
      for (final title in const [
        'Menuet en sol',
        'Bagatelle n° 25 en la mineur, « Lettre à Élise »',
        'Jésus que ma joie demeure, choral de la cantate BWV 147, à deux mains',
      ])
        SizedBox(
          width: 230,
          child: PieceTitle(
            title,
            size: TitleSize.s18,
            longSize: TitleSize.s16,
          ),
        ),
    ]),
  ],
);
