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
import 'package:music/components/measure_bar.dart';
import 'package:music/theme/cymbra_metrics.dart';

import 'catalogue_entry.dart';

final measureBarSamples = CatalogueEntry(
  'measure_bar',
  (context) => [
    CatalogueSection('MeasureBar', [
      SizedBox(
        width: 860,
        child: Column(
          spacing: Gaps.lg,
          children: [
            MeasureBar(
              notes: [for (var i = 0; i < 40; i++) 4 + i * 7 % 17],
              current: 6,
              fraction: .5,
              range: const (4, 20),
              onRange: _pass,
              label: 'Mesures',
            ),
            const MeasureBar(
              notes: [1, 1, 1, 1, 1, 1, 1, 1],
              numbered: true,
              current: 2,
              fraction: .5,
              label: 'Mesures',
            ),
          ],
        ),
      ),
    ]),
  ],
);

void _pass(int _, int _) {}
