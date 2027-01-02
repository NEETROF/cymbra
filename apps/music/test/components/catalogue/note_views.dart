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
import 'package:music/components/cards.dart';
import 'package:music/components/note_views.dart';

import 'catalogue_entry.dart';

final noteViewsSamples = CatalogueEntry(
  'note_views',
  (context) => [
    CatalogueSection('GrandStaff, on paper, and FullKeyboard', [
      for (final (step, alter) in const [(33, 0), (30, 1), (56, 0)])
        SizedBox(
          width: 200,
          height: 230,
          child: PaperSurface(
            child: GrandStaff(
              note: (step: step, alter: alter),
              semanticLabel: '$step',
            ),
          ),
        ),
      SizedBox(
        height: 100,
        child: FullKeyboard(
          held: const {69},
          recent: const {62, 65},
          labels: {for (var i = 1; i < 9; i++) 12 + 12 * i: '$i'},
          semanticLabel: 'La 4',
        ),
      ),
    ]),
  ],
);
