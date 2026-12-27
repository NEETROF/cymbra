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
import 'package:music/components/cards.dart';
import 'package:music/components/score_bar.dart';
import 'package:music/theme/cymbra_metrics.dart';

import 'catalogue_entry.dart';

final surfacesSamples = CatalogueEntry(
  'surfaces',
  (context) => [
    CatalogueSection('Card, PaperSurface, EmptySlot, ScoreBar, progress', [
      const CatalogueBox(
        Card(
          child: Padding(padding: _inside, child: _Bars()),
        ),
      ),
      const CatalogueBox(PaperSurface(padding: _inside, child: _Bars())),
      const CatalogueBox(EmptySlot(label: 'Place libre')),
    ]),
  ],
);

const _inside = EdgeInsets.all(Gaps.xl);

class _Bars extends StatelessWidget {
  const _Bars();

  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
    children: const [
      ScoreBar(value: .45, steps: [.6, .9], semanticLabel: '45 %'),
      ScoreBar(value: .94, semanticLabel: '94 %'),
      LinearProgressIndicator(value: .3, minHeight: 6),
    ],
  );
}
