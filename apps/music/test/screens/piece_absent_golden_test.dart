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

@Tags(['golden'])
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/screens/piece_screen.dart';
import 'package:music/state/notation_data.dart';
import 'package:music/state/notation_notifier.dart';
import 'package:music/state/playable_now.dart';
import 'package:music/state/recent_pieces.dart';
import 'package:music/state/score_catalog.dart';

import '../support/player_harness.dart';

class _Absent extends Notation {
  @override
  NotationData build() =>
      const NotationData(failure: ScoreLoadFailure.offlineUnavailable);
}

CatalogEntry _piece(String title, String composer, String notes) =>
    CatalogEntry(
      id: title,
      title: title,
      composer: composer,
      level: PracticeLevel.beginner,
      openingNotes: notes,
    );

/// The screen of `Refonte-etat-lecteur-absent-*`, beside its drawings.
void main() {
  const formats = {
    'phone': (
      Size(956, 440),
      TargetPlatform.iOS,
      FakeViewPadding(left: 62, right: 62, bottom: 21),
    ),
    'tablet': (
      Size(1376, 1032),
      TargetPlatform.iOS,
      FakeViewPadding(top: 32, bottom: 20),
    ),
    'desktop': (Size(1440, 900), TargetPlatform.macOS, FakeViewPadding.zero),
  };
  final pieces = [
    _piece(
      'Arabesque n° 1',
      'Claude Debussy',
      '1 G2 4 4/4 r/4 E4/8 G4/8 A4/8 B4/8 A4/8 G4/8',
    ),
    _piece(
      'Gymnopédie n° 1',
      'Erik Satie',
      '1 G2 2 3/4 r/4 F5/4 A5/4 | G5/4 F5/4 C5/4 | B4/4 C5/4 D5/4',
    ),
    _piece(
      'Frère Jacques',
      'Traditionnel',
      '1 G2 0 4/4 C4/4 D4/4 E4/4 C4/4 | C4/4 D4/4 E4/4 C4/4',
    ),
    _piece(
      'Menuet en sol',
      'Christian Petzold',
      '1 G2 1 3/4 D5/4 G4/8 A4/8 B4/8 C5/8 | D5/4 G4/4 G4/4',
    ),
  ];

  for (final MapEntry(key: format, value: (size, platform, padding))
      in formats.entries) {
    for (final brightness in Brightness.values) {
      final name = '${brightness.name}_$format';
      testWidgets(name, (t) async {
        debugDefaultTargetPlatformOverride = platform;
        t.platformDispatcher.platformBrightnessTestValue = brightness;
        addTearDown(t.platformDispatcher.clearAllTestValues);
        t.view.padding = padding;
        final h = PlayerHarness(t);
        await h.open(
          size: size,
          locale: const Locale('fr'),
          overrides: [
            notationProvider.overrideWith(_Absent.new),
            playableNowProvider.overrideWith((_) async => pieces),
            bestScoresProvider.overrideWithValue(const {
              'Arabesque n° 1': 45,
              'Gymnopédie n° 1': 52,
              'Frère Jacques': 20,
              'Menuet en sol': 78,
            }),
          ],
          screen: PieceScreen(
            entry: _piece('Lettre à Élise', 'Ludwig van Beethoven', ''),
          ),
        );
        await h.settle(20);
        await expectLater(
          find.byType(PieceScreen),
          matchesGoldenFile('goldens/piece_absent_$name.png'),
        );
        await h.close();
        debugDefaultTargetPlatformOverride = null;
      });
    }
  }
}
