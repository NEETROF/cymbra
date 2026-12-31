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
import 'package:music/state/practice_places.dart';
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

/// The same under its long title.
CatalogEntry longEntry(String title) => catalogEntryFromHit(
  longTitled(
    [...drawnPieces, ...drawnBeats].firstWhere((hit) => hit.title == title),
  ),
);

/// The same pieces under their long titles.
List<PlayedPiece> longPlayed(List<PlayedPiece> pieces) => [
  for (final p in pieces) p.copyWith(entry: longEntry(p.entry.title)),
];

/// A piece played [tries] times on the whole piece, or as [mixed] says, the last
/// on [day].
PlayedPiece playedSample(
  String title,
  DateTime day,
  List<int> tries, {
  int? count,
  bool holds = false,
  bool mastered = false,
  PartBest? part,
  List<PieceTry>? mixed,
}) {
  final entry = drawnEntry(title);
  final all =
      mixed ??
      [
        for (final t in tries)
          (
            at: day,
            score: t.toDouble(),
            way: PlayedWay.whole,
            muted: const {},
            id: null,
          ),
      ];
  double? bestOf(PlayedWay way) => all
      .where((t) => t.way == way)
      .map((t) => t.score)
      .fold(null, (a, b) => a == null || b > a ? b : a);
  return PlayedPiece(
    entry: entry,
    instrument: entry.instrument == ScoreInstrument.percussion
        ? AppInstrument.drums
        : AppInstrument.keyboard,
    playedAt: day,
    best: bestOf(PlayedWay.whole),
    holdsPlace: holds,
    mastered: mastered,
    partBests: [
      ?part,
      for (final (way, hand) in const [
        (PlayedWay.rightHand, 'right'),
        (PlayedWay.leftHand, 'left'),
      ])
        if (bestOf(way) case final score?)
          (part: (hand: hand, muted: const {}), score: score),
      if (bestOf(PlayedWay.partOfKit) case final score?)
        (part: (hand: null, muted: const {'kick'}), score: score),
    ],
    tryCount: count ?? (all.length + (part == null ? 0 : 1)),
    tries: all,
  );
}

/// Tries in the order played: `D` for the right hand, `G` for the left one, `P`
/// for the kit without its bass drum, nothing for the whole.
List<PieceTry> mixedTries(DateTime day, String tries) => [
  for (final t in tries.split(' '))
    (
      at: day,
      score: double.parse(t.replaceAll(RegExp('[DGP]'), '')),
      way: switch (t[0]) {
        'D' => PlayedWay.rightHand,
        'G' => PlayedWay.leftHand,
        'P' => PlayedWay.partOfKit,
        _ => PlayedWay.whole,
      },
      muted: t[0] == 'P' ? const {'kick'} : const {},
      id: null,
    ),
];

DateTime _day(int month, int day) => DateTime(2026, month, day, 12);

/// The tries of the minuet of the drawings, one hand after the other.
const drawnMinuet = 'D58 D76 G49 D92 G81 63 70 78';

/// The pieces of `Refonte-scores-*`, those of its catalogue at least.
List<PlayedPiece> drawnPlayed({
  String minuet = drawnMinuet,
  int? minuetCount,
}) => [
  playedSample('Arabesque n° 1', _day(12, 16), [
    20, 25, 30, 28, 35, 38, 40, 45, 41, //
  ], holds: true),
  playedSample(
    'Gymnopédie n° 1',
    _day(12, 15),
    const [],
    mixed: mixedTries(_day(12, 15), 'D30 D35 D40 D44 D48 D52 D50'),
    holds: true,
  ),
  playedSample(
    'Menuet en sol',
    _day(12, 10).add(const Duration(days: 1)),
    const [],
    mixed: mixedTries(_day(12, 11), minuet),
    count: minuetCount,
  ),
  playedSample(
    'Frère Jacques',
    _day(12, 14),
    const [],
    mixed: mixedTries(_day(12, 14), 'G20'),
    holds: true,
  ),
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
