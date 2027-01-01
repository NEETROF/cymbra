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
import 'package:music/components/kit_picture.dart';

import 'catalogue_entry.dart';

final kitPictureSamples = CatalogueEntry(
  'kit_picture',
  (context) => [
    const CatalogueSection('KitPicture: plain, lit, wrong, to learn, absent', [
      SizedBox(
        width: 520,
        height: 312,
        child: KitPicture(
          semanticLabel: 'Ta batterie',
          marks: {
            KitPart.kick: KitMark.lit,
            KitPart.snare: KitMark.wrong,
            KitPart.tomHigh: KitMark.lit,
            KitPart.tomLow: KitMark.waiting,
            KitPart.tomFloor: KitMark.absent,
            KitPart.crash: KitMark.waiting,
          },
          checked: {KitPart.snare, KitPart.hiHat},
          labels: {
            KitPart.kick: 'Grosse caisse',
            KitPart.snare: 'Caisse claire',
            KitPart.hiHat: 'Charley',
            KitPart.tomHigh: 'Tom aigu',
            KitPart.tomHiMid: 'Tom médium aigu',
            KitPart.tomLow: 'Tom grave',
            KitPart.tomFloor: 'Tom basse grave',
            KitPart.crash: 'Crash',
          },
        ),
      ),
    ]),
    const CatalogueSection('KitPicture: what a piece of music leaves out', [
      SizedBox(
        width: 520,
        height: 312,
        child: KitPicture(
          semanticLabel: 'Ta batterie',
          marks: {
            KitPart.tomHigh: KitMark.faint,
            KitPart.tomLow: KitMark.faint,
            KitPart.crash: KitMark.faint,
          },
          checked: {KitPart.kick, KitPart.snare, KitPart.tomFloor},
          labels: {
            KitPart.kick: 'Grosse caisse',
            KitPart.tomHigh: 'Tom aigu',
            KitPart.tomFloor: 'Tom basse',
            KitPart.crash: 'Crash',
          },
        ),
      ),
    ]),
  ],
);
