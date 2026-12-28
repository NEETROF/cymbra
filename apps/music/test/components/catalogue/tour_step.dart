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
import 'package:music/components/tour_step.dart';

import 'catalogue_entry.dart';

final tourStepSamples = CatalogueEntry(
  'tour_step',
  (context) => [
    CatalogueSection('TourStep', [
      const SizedBox(
        width: 640,
        height: 340,
        child: TourStep(
          target: Rect.fromLTWH(420, 14, 160, 44),
          title: 'Change de vue',
          text: 'La même musique, trois façons de la lire.',
          progress: '3 sur 5',
          next: 'Suivant',
          onNext: nothing,
          skip: 'Passer la visite',
          onSkip: nothing,
        ),
      ),
    ]),
  ],
);
