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
import 'package:music/components/score_sheet.dart';
import 'package:music/theme/cymbra_metrics.dart';

import 'catalogue_entry.dart';

final scoreSheetSamples = CatalogueEntry(
  'score_sheet',
  (context) => [
    CatalogueSection('ScoreSheet', [
      SizedBox(
        width: 860,
        child: Column(
          spacing: Gaps.lg,
          children: [
            for (final dark in [false, true])
              SizedBox(
                height: 72,
                child: ScoreSheet(
                  dark: dark,
                  child: const Center(child: Text('La partition')),
                ),
              ),
          ],
        ),
      ),
    ]),
  ],
);
