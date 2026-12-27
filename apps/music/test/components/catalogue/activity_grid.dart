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
import 'package:music/components/activity_grid.dart';

import 'catalogue_entry.dart';

final activityGridSamples = CatalogueEntry(
  'activity_grid',
  (context) => [
    CatalogueSection('ActivityGrid', [
      SizedBox(
        width: 260,
        child: ActivityGrid(
          semanticLabel: 'Jours joués',
          weeks: [
            for (var week = 0; week < 12; week++)
              [
                for (var day = 0; day < 7; day++)
                  week == 11 && day > 3
                      ? null
                      : (sessions: (week * 7 + day * 5) % 4, tooltip: ''),
              ],
          ],
        ),
      ),
    ]),
  ],
);
