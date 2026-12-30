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
import 'package:music/state/home_pieces.dart';
import 'package:music/state/instrument_context.dart';
import 'package:music/state/recent_pieces.dart';
import 'package:music/state/saved_catalog_scores.dart';
import 'package:music/state/score_catalog.dart';

import 'drawn_catalogue.dart';

/// The day the drawings are looked at: a Wednesday.
final playedNow = DateTime(2026, 12, 16, 18);

/// A piece of the drawn catalogue.
CatalogEntry drawnEntry(String title) => catalogEntryFromHit(
  [...drawnPieces, ...drawnBeats].firstWhere((hit) => hit.title == title),
);

/// A piece played [tries] times, each one on the whole piece, the last on
/// [day].
PlayedPiece playedSample(
  String title,
  DateTime day,
  List<int> tries, {
  int? count,
  bool holds = false,
  bool mastered = false,
  PartBest? part,
}) {
  final entry = drawnEntry(title);
  return PlayedPiece(
    entry: entry,
    instrument: entry.instrument == ScoreInstrument.percussion
        ? AppInstrument.drums
        : AppInstrument.keyboard,
    playedAt: day,
    best: tries.isEmpty
        ? null
        : tries.reduce((a, b) => a > b ? a : b).toDouble(),
    holdsPlace: holds,
    mastered: mastered,
    partBest: part,
    tryCount: count ?? (tries.length + (part == null ? 0 : 1)),
    wholeTryCount: count ?? tries.length,
    tries: [for (final t in tries) (at: day, score: t.toDouble())],
  );
}

DateTime _day(int month, int day) => DateTime(2026, month, day, 12);

/// The pieces of `Refonte-scores-*`, those of its catalogue at least.
List<PlayedPiece> drawnPlayed({List<int>? minuet, int? minuetCount}) => [
  playedSample('Arabesque n° 1', _day(12, 16), [
    20, 25, 30, 28, 35, 38, 40, 45, 41, //
  ], holds: true),
  playedSample('Gymnopédie n° 1', _day(12, 15), [
    30, 35, 40, 44, 48, 52, 50, //
  ], holds: true),
  playedSample(
    'Menuet en sol',
    _day(12, 10).add(const Duration(days: 1)),
    minuet ?? [41, 48, 55, 52, 63, 70, 78, 74],
    count: minuetCount,
  ),
  playedSample('Frère Jacques', _day(12, 14), [20], holds: true),
  playedSample('Prélude en do majeur', _day(12, 13), [
    40, 50, 55, 60, 71, 66, //
  ]),
  playedSample('Sonatine op. 36 n° 1', _day(12, 5), [50, 55, 60, 62, 66]),
  playedSample('Prélude en mi mineur', _day(12, 4), [25, 30, 35, 33]),
  playedSample('Jésus que ma joie demeure', _day(11, 28), [50, 58, 61]),
  playedSample('Lettre à Élise', _day(11, 9), [80, 94], mastered: true),
];

/// The pieces played, already there, with the swaps asked for in [swaps].
class SampleRecentPieces extends RecentPieces {
  SampleRecentPieces(this._pieces);

  final List<PlayedPiece> _pieces;
  // ignore: avoid_public_notifier_properties
  final List<(String, String)> swaps = [];

  @override
  Future<List<PlayedPiece>> build() async => _pieces;

  @override
  Future<void> swap({
    required String leaving,
    required CatalogEntry arriving,
    required bool isPercussion,
  }) async => swaps.add((leaving, arriving.id));
}

/// What the screens about the pieces played read, [offline] for those that
/// cannot be opened.
List<Override> playedOverrides(
  SampleRecentPieces Function() recent, {
  bool drums = false,
  Set<String> offline = const {},
  List<CatalogEntry> toDiscover = const [],
}) => [
  recentPiecesProvider.overrideWith(recent),
  recentPiecesOfInstrumentProvider.overrideWith(
    (ref) async => [
      for (final p in await ref.watch(recentPiecesProvider.future))
        if ((p.instrument == AppInstrument.drums) == drums) p,
    ],
  ),
  effectiveInstrumentContextProvider.overrideWithValue(
    drums ? AppInstrument.drums : AppInstrument.keyboard,
  ),
  unreachablePiecesProvider.overrideWith((ref) async => offline),
  piecesToDiscoverProvider.overrideWith((ref) async => toDiscover),
];
