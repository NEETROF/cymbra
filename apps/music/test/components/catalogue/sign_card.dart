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
import 'package:music/components/sign_card.dart';
import 'package:music/notation/music_signs.dart';

import 'catalogue_entry.dart';

final signCardSamples = CatalogueEntry(
  'sign_card',
  (context) => [
    CatalogueSection('SignCard, chosen or not', [
      for (final (sign, name, hint) in const [
        (MusicSign.sharp, 'Dièse', 'la touche à droite'),
        (MusicSign.repeatEnd, 'Fin de reprise', 'retourne au début'),
      ])
        SizedBox(
          width: 166,
          height: SignCard.heightOf(context),
          child: SignCard(
            sign: sign,
            name: name,
            hint: hint,
            percussion: false,
            selected: sign == MusicSign.sharp,
            onPressed: nothing,
          ),
        ),
    ]),
  ],
);
