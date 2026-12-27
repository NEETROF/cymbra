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
import 'package:music/components/fading_edge.dart';
import 'package:music/components/kit_piece_icon.dart';
import 'package:music/components/outlined_panel.dart';
import 'package:music/components/page_button.dart';

import 'catalogue_entry.dart';

final pagePartsSamples = CatalogueEntry(
  'page_parts',
  (context) => [
    CatalogueSection('PageButton, KitPieceIcon, OutlinedPanel, FadingEdge', [
      const PageButton(label: 'Revenir', onPressed: nothing),
      for (final shape in KitPieceShape.values) KitPieceIcon(shape),
      const CatalogueBox(
        OutlinedPanel(child: Center(child: Text('Rien reçu'))),
      ),
      CatalogueBox(
        FadingEdge(
          child: ListView(
            children: [for (var i = 1; i < 9; i++) Text('Ligne $i')],
          ),
        ),
      ),
    ]),
  ],
);
