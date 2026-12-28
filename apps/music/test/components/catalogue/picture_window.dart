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
import 'package:music/components/picture_window.dart';
import 'package:music/components/points.dart';
import 'package:music/painters/sound_picture_painter.dart';
import 'package:music/theme/cymbra_metrics.dart';

import 'catalogue_entry.dart';

final pictureWindowSamples = CatalogueEntry(
  'picture_window',
  (context) => [
    CatalogueSection('PictureWindow with PriceBox and QuietAction', [
      SizedBox(
        width: 692,
        height: context.metrics.compact ? 332 : 544,
        child: PictureWindow(
          picture: soundPicturePainter(SoundModel.grand),
          title: 'Débloquer le piano à queue ?',
          text: 'Alexander Holm · CC-BY 3.0',
          leading: context.metrics.compact
              ? null
              : const QuietAction(
                  icon: Icons.play_arrow_rounded,
                  label: 'Écouter',
                  onPressed: nothing,
                ),
          actions: const [
            OutlinedButton(onPressed: nothing, child: Text('Annuler')),
            FilledButton(onPressed: nothing, child: Text('Débloquer')),
          ],
          children: const [
            PriceBox(
              price: '120 points',
              balance: 'Tu as 140 points',
              left: 'Il t’en restera 20',
            ),
          ],
        ),
      ),
    ]),
  ],
);
