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
import 'package:music/components/score_file_row.dart';
import 'package:music/theme/cymbra_metrics.dart';
import 'package:music/theme/cymbra_tokens.dart';

import 'catalogue_entry.dart';

final scoreFileRowSamples = CatalogueEntry(
  'score_file_row',
  (context) => [
    CatalogueSection('ScoreFileRow, RowOutcome', [
      SizedBox(
        width: 560,
        height: context.metrics.compact ? 74 : 143,
        child: ScoreFileRow(
          title: 'Valse du dimanche',
          text: 'valse-du-dimanche.mxl',
          trailing: RowOutcome(
            label: 'Ajoutée',
            icon: Icons.check_circle,
            color: context.tokens.success,
          ),
        ),
      ),
    ]),
  ],
);
