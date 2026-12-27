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
import 'package:music/components/device_row.dart';
import 'package:music/components/listening_rings.dart';
import 'package:music/components/outcome_page.dart';
import 'package:music/theme/cymbra_metrics.dart';

import 'catalogue_entry.dart';

final setupPagesSamples = CatalogueEntry(
  'setup_pages',
  (context) => [
    const CatalogueSection('ListeningRings, DeviceRow, AdviceCards', [
      SizedBox.square(dimension: 200, child: ListeningRings()),
      SizedBox(
        width: 400,
        child: Column(
          spacing: Gaps.sm,
          children: [
            DeviceRow(
              icon: Icons.mic,
              name: 'Micro de l’appareil',
              note: 'Conseillé',
              selected: true,
            ),
            DeviceRow(
              icon: Icons.usb,
              name: 'Micro branché en USB',
              note: 'Yeti',
              onTap: nothing,
            ),
            DeviceRow(
              icon: Icons.headphones,
              name: 'Casque sans fil',
              note: 'Trop lent pour jouer',
            ),
          ],
        ),
      ),
      AdviceCards([
        (
          icon: Icons.piano,
          title: 'Allume-le',
          text: 'Beaucoup de claviers ne sont reconnus qu’une fois allumés.',
        ),
        (
          icon: Icons.cable,
          title: 'Vérifie le câble',
          text: 'Certains câbles USB servent seulement à recharger.',
        ),
      ]),
    ]),
  ],
);
