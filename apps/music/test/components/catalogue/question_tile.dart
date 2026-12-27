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
import 'package:music/components/question_tile.dart';

import 'catalogue_entry.dart';

final questionTileSamples = CatalogueEntry(
  'question_tile',
  (context) => [
    CatalogueSection('QuestionTile, open and closed', [
      for (final open in const [true, false])
        SizedBox(
          width: 440,
          child: Card(
            child: QuestionTile(
              question: 'Comment est calculé mon score ?',
              answer: 'La moitié vient du rythme.',
              open: open,
              separated: false,
              height: 48,
              onPressed: nothing,
            ),
          ),
        ),
    ]),
  ],
);
