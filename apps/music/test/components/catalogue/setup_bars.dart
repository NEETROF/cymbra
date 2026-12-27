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
import 'package:music/components/delay_gauge.dart';
import 'package:music/components/step_bar.dart';
import 'package:music/components/strength_bar.dart';
import 'package:music/theme/cymbra_tokens.dart';

import 'catalogue_entry.dart';

final setupBarsSamples = CatalogueEntry(
  'setup_bars',
  (context) => [
    CatalogueSection('StepBar, StrengthBar, DelayGauge', [
      const CatalogueBox(
        Center(child: StepBar(done: 3, total: 8, semanticLabel: '4 / 8')),
      ),
      CatalogueBox(
        Center(
          child: StrengthBar(velocity: 96, color: context.tokens.rightHand),
        ),
      ),
      for (final ms in const [64.0, 162.0])
        SizedBox(
          width: 400,
          child: DelayGauge(
            ms: ms,
            limitMs: 114,
            withinLabel: 'Jeu libre et M’attendre',
            beyondLabel: 'M’attendre seulement',
            semanticLabel: '$ms ms',
          ),
        ),
    ]),
  ],
);
