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

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/preferences_service.dart';
import 'catalog_entry_json.dart';
import 'instrument_context.dart';
import 'music_data_epoch.dart';
import 'now_provider.dart';
import 'session_notifier.dart';
import 'score_catalog.dart';

part 'recent_pieces.freezed.dart';
part 'recent_pieces.g.dart';

/// Where the list of [userId] is stored, or that of a guest when null.
String recentPiecesKey(String? userId) => 'recent_pieces:${userId ?? 'guest'}';

/// A piece the player has started at least once.
@freezed
abstract class PlayedPiece with _$PlayedPiece {
  const factory PlayedPiece({
    required CatalogEntry entry,
    required AppInstrument instrument,
    required DateTime playedAt,

    /// Best score on the whole piece, 0 to 100. Null while no run of the whole
    /// piece was finished: one hand, or part of the kit, does not count.
    double? best,
  }) = _PlayedPiece;
}

/// The pieces played on this device, latest first, for the home of the redesign
/// (change: restyle-music-app). One list per account, and one for a guest:
/// nothing passes from one to the other. `add-music-practice-places` extends it.
@Riverpod(keepAlive: true)
class RecentPieces extends _$RecentPieces {
  /// How many pieces are kept.
  static const int limit = 200;

  Future<void> _writes = Future<void>.value();

  @override
  Future<List<PlayedPiece>> build() async {
    ref.watch(musicDataEpochProvider);
    final userId = ref.watch(currentUserIdProvider);
    final raw = await ref
        .watch(preferencesServiceProvider)
        .getString(recentPiecesKey(userId));
    return _decode(raw);
  }

  /// [entry] was started: it becomes the latest piece, its best is kept.
  Future<void> markPlayed(CatalogEntry entry, {required bool isPercussion}) =>
      _update(entry, isPercussion: isPercussion);

  /// A run of [entry] was finished with [score], from 0 to 100. [wholePiece] is
  /// false for one hand or part of the kit, which never changes the best.
  Future<void> recordScore(
    CatalogEntry entry, {
    required bool isPercussion,
    required double score,
    required bool wholePiece,
  }) => _update(
    entry,
    isPercussion: isPercussion,
    score: wholePiece ? score : null,
  );

  /// One change after the other: a start and its score must not overwrite each
  /// other.
  Future<void> _update(
    CatalogEntry entry, {
    required bool isPercussion,
    double? score,
  }) {
    final userId = ref.read(currentUserIdProvider);
    return _writes = _writes.then((_) async {
      try {
        await future;
        final prefs = ref.read(preferencesServiceProvider);
        // From the storage, not the state: an erasure empties the storage first,
        // and what it forgot must not be written again.
        final pieces = _decode(await prefs.getString(recentPiecesKey(userId)));
        // The account changed meanwhile: this run belongs to the former one.
        if (ref.read(currentUserIdProvider) != userId) return;
        final former = pieces.where((p) => p.entry == entry).firstOrNull;
        final bests = [?former?.best, ?score];
        final next = [
          PlayedPiece(
            entry: entry,
            instrument: isPercussion
                ? AppInstrument.drums
                : AppInstrument.keyboard,
            playedAt: ref.read(nowFnProvider)(),
            best: bests.isEmpty ? null : bests.reduce((a, b) => a > b ? a : b),
          ),
          for (final p in pieces)
            if (p.entry != entry) p,
        ].take(limit).toList(growable: false);
        state = AsyncData(next);
        await prefs.setString(
          recentPiecesKey(userId),
          jsonEncode([for (final p in next) _toJson(p)]),
        );
      } catch (e) {
        // This one is lost, the next ones are not: the chain goes on.
        debugPrint('played piece not kept ($e)');
      }
    });
  }

  static Map<String, dynamic> _toJson(PlayedPiece p) => {
    'entry': catalogEntryToJson(p.entry),
    'instrument': p.instrument.name,
    'playedAt': p.playedAt.millisecondsSinceEpoch,
    if (p.best != null) 'best': p.best,
  };

  /// An unreadable list counts as no list.
  static List<PlayedPiece> _decode(String? raw) {
    if (raw == null) return const [];
    try {
      return [
        for (final j in (jsonDecode(raw) as List).cast<Map<String, dynamic>>())
          PlayedPiece(
            entry: catalogEntryFromJson(j['entry'] as Map<String, dynamic>),
            instrument: AppInstrument.values.byName(j['instrument'] as String),
            playedAt: DateTime.fromMillisecondsSinceEpoch(j['playedAt'] as int),
            best: (j['best'] as num?)?.toDouble(),
          ),
      ];
    } catch (_) {
      return const [];
    }
  }
}

/// The best score of each piece on this device, from 0 to 100, by piece id. A piece
/// never finished as a whole has none.
@riverpod
Map<String, int> bestScores(Ref ref) => {
  for (final PlayedPiece(:entry, :best)
      in ref.watch(recentPiecesProvider).valueOrNull ?? const <PlayedPiece>[])
    if (best != null) entry.id: best.round(),
};

/// The pieces played on the current instrument, latest first.
@riverpod
Future<List<PlayedPiece>> recentPiecesOfInstrument(Ref ref) async {
  final instrument = ref.watch(effectiveInstrumentContextProvider);
  final pieces = await ref.watch(recentPiecesProvider.future);
  return [
    for (final p in pieces)
      if (p.instrument == instrument) p,
  ];
}
