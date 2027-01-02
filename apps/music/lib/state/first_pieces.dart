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
    // Ode to Joy, Twinkle, Twinkle and the Minuet in G.
    (id: '01a2a827-6782-71a3-8fa4-37b4e780d276', rhythm: null),
    (id: '01a2ccfe-14b5-76a1-a2f2-3642cd916fce', rhythm: null),
    (id: '01a2a826-90f6-75a3-b0e8-e16f0bbcf6f3', rhythm: null),
  ],
  AppInstrument.drums: [
    // First Steps, Basic Rock and Open Groove.
    (
      id: '01a2ccfe-153b-7461-975c-8a0ac40a747f',
      rhythm: FirstPieceRhythm.quarters,
    ),
    (
      id: '01a2ccfe-1540-77c1-b1bd-c03f2c72a4e6',
      rhythm: FirstPieceRhythm.eighths,
    ),
    (
      id: '01a2ccfe-1515-7250-a952-a273610903b9',
      rhythm: FirstPieceRhythm.openHiHat,
    ),
  ],
};

/// The first pieces for [instrument], those of the piano when the drums were
/// hidden meanwhile.
@riverpod
List<FirstPiece> firstPieces(Ref ref, AppInstrument instrument) {
  final catalog = {
    for (final e in ref.watch(scoreCatalogProvider)) e.catalogId: e,
  };
  List<FirstPiece> of(AppInstrument instrument) => [
    for (final piece in _firstPieces[instrument]!)
      if (catalog[piece.id] case final entry?)
        (entry: entry, bars: entry.measureCount!, rhythm: piece.rhythm),
  ];
  final pieces = of(instrument);
  return pieces.isEmpty ? of(AppInstrument.keyboard) : pieces;
}
