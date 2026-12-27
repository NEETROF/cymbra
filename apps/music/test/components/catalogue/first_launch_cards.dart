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
import 'package:music/components/first_launch_cards.dart';
import 'package:music/theme/cymbra_metrics.dart';

import 'catalogue_entry.dart';

final firstLaunchCardsSamples = CatalogueEntry(
  'first_launch_cards',
  (context) => [
    const CatalogueSection('InstrumentCard, FirstPieceCard', [
      _Panel(
        InstrumentCard(
          label: 'Piano',
          openingNotes: '1 G2 0 4/4 E4/4 E4/4 F4/4 G4/4 | G4/4 F4/4 E4/4 D4/4',
          drums: false,
          onPressed: nothing,
        ),
      ),
      _Panel(
        InstrumentCard(
          label: 'Batterie',
          openingNotes: null,
          drums: true,
          onPressed: nothing,
        ),
      ),
      _Panel(
        FirstPieceCard(
          openingNotes: '1 G2 0 4/4 E4/4 E4/4 F4/4 G4/4',
          drums: false,
          title: 'Ode à la joie',
          level: 'Débutant',
          length: '16 mesures',
          onPressed: nothing,
        ),
      ),
    ]),
  ],
);

/// The room a panel has on a page of its format.
class _Panel extends StatelessWidget {
  const _Panel(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox.fromSize(
    size: context.metrics.compact ? const Size(410, 412) : const Size(672, 760),
    child: child,
  );
}
