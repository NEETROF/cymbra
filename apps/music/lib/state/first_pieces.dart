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

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'instrument_context.dart';
import 'score_catalog.dart';

part 'first_pieces.g.dart';

/// What the bars of a drum piece are made of, said next to their number.
enum FirstPieceRhythm { quarters, eighths, openHiHat }

/// One of the pieces offered at first launch.
typedef FirstPiece = ({CatalogEntry entry, int bars, FirstPieceRhythm? rhythm});

/// The pieces offered at first launch (change:
/// ask-music-instrument-at-first-launch), all included in the app. This is the
/// one place to change them.
const _firstPieces = {
  AppInstrument.keyboard: [
    (id: 'ode-to-joy', bars: 16, rhythm: null),
    (id: 'twinkle', bars: 73, rhythm: null),
    (id: 'minuet-in-g', bars: 32, rhythm: null),
  ],
  AppInstrument.drums: [
    (id: 'premiers-pas-batterie', bars: 8, rhythm: FirstPieceRhythm.quarters),
    (id: 'rock-basique', bars: 8, rhythm: FirstPieceRhythm.eighths),
    (id: 'groove-ouvert', bars: 8, rhythm: FirstPieceRhythm.openHiHat),
  ],
};

/// The first pieces for [instrument], those of the piano when the drums were
/// hidden meanwhile.
@riverpod
List<FirstPiece> firstPieces(Ref ref, AppInstrument instrument) {
  final catalog = {for (final e in ref.watch(scoreCatalogProvider)) e.id: e};
  List<FirstPiece> of(AppInstrument instrument) => [
    for (final piece in _firstPieces[instrument]!)
      if (catalog[piece.id] case final entry?)
        (entry: entry, bars: piece.bars, rhythm: piece.rhythm),
  ];
  final pieces = of(instrument);
  return pieces.isEmpty ? of(AppInstrument.keyboard) : pieces;
}
