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

import 'package:flutter/foundation.dart' show debugPrint, listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenable, Ref;
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/connectivity_service.dart';
import '../services/play_sync_service.dart';
import '../services/preferences_service.dart';
import 'account_pieces.dart';
import 'catalog_entry_json.dart';
import 'instrument_context.dart';
import 'music_data_epoch.dart';
import 'music_data_erasure.dart';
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
  const PlayedPiece._();

  const factory PlayedPiece({
    required CatalogEntry entry,

    /// The other ids the same piece is known under, as [CatalogEntry.id].
    @Default(<String>{}) Set<String> otherIds,
    required AppInstrument instrument,
    required DateTime playedAt,

    /// Best score on the whole piece, 0 to 100. Null while no run of the whole
    /// piece was finished: one hand, or part of the kit, does not count.
    double? best,
  }) = _PlayedPiece;

  /// One piece out of [same] and what is newly known of it: every id, the latest
  /// date, the highest best.
  factory PlayedPiece.joining(
    Iterable<PlayedPiece> same, {
    required CatalogEntry entry,
    Set<String> otherIds = const {},
    required AppInstrument instrument,
    required DateTime playedAt,
    double? best,
  }) {
    final bests = [?best, for (final p in same) ?p.best];
    return PlayedPiece(
      entry: entry,
      otherIds: {...otherIds, for (final p in same) ...p.ids}..remove(entry.id),
      instrument: instrument,
      playedAt: [
        playedAt,
        for (final p in same) p.playedAt,
      ].reduce((a, b) => a.isAfter(b) ? a : b),
      best: bests.isEmpty ? null : bests.reduce((a, b) => a > b ? a : b),
    );
  }

  Set<String> get ids => {entry.id, ...otherIds};

  bool isAnyOf(Set<String> others) => ids.any(others.contains);
}

/// The pieces played, latest first, for the home of the redesign (change:
/// restyle-music-app): those of this device, joined by those the server knows for the
/// account (change: add-music-played-pieces). One list per account, and one for a
/// guest: nothing passes from one to the other. `add-music-practice-places` extends it.
@Riverpod(keepAlive: true)
class RecentPieces extends _$RecentPieces {
  /// How many pieces are kept.
  static const int limit = 200;

  /// How long the first answer of the server is waited for on a device that knows
  /// no piece of the account: a player must not be welcomed as a new one.
  static const Duration firstAnswer = Duration(seconds: 2);

  Future<void> _writes = Future<void>.value();

  /// Not through [ref], which refuses between a change of account, or an erasure,
  /// and the next [build]: work that waited would then be lost.
  T _read<T>(ProviderListenable<T> provider) => ref.container.read(provider);

  @override
  Future<List<PlayedPiece>> build() async {
    ref.watch(musicDataEpochProvider);
    final userId = ref.watch(currentUserIdProvider);
    if (userId == null) return _stored(null);
    final connectivity = ref.watch(connectivityServiceProvider);
    final online = connectivity.onOnline.listen(
      (_) => unawaited(_show(userId, after: _addAccountPieces(userId))),
    );
    ref.onDispose(online.cancel);

    final pieces = await _stored(userId);
    final added = _addAccountPieces(userId);
    if (pieces.isEmpty && !await connectivity.isDefinitelyOffline()) {
      final inTime = await added.timeout(firstAnswer, onTimeout: () => false);
      if (inTime) return _stored(userId);
    }
    unawaited(_show(userId, after: added));
    return pieces;
  }

  /// Adds what the server knows to the storage (change: add-music-played-pieces).
  /// Whether anything changed: never without an answer, and never when the answer
  /// is that of a former account or from before an erasure.
  Future<bool> _addAccountPieces(String userId) async {
    final epochs = _read(musicDataEpochProvider.notifier);
    final epoch = _read(musicDataEpochProvider);
    bool isCurrent() =>
        epochs.isNow(epoch) && _read(currentUserIdProvider) == userId;
    try {
      final erasure = _read(musicDataErasureProvider.notifier);
      if (!await erasure.ensureFresh() || !isCurrent()) return false;
      final account = await _read(playSyncServiceProvider).playedPieces();
      return await _change(userId, (pieces) {
        if (!isCurrent()) return null;
        return mergePlayedPieces(pieces, account, limit: limit);
      });
    } catch (e) {
      // Offline, or a server that does not know the call: the device goes on alone.
      debugPrint('pieces of the account not read ($e)');
      return false;
    }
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

  Future<void> _update(
    CatalogEntry entry, {
    required bool isPercussion,
    double? score,
  }) {
    final userId = _read(currentUserIdProvider);
    final written = _change(userId, (pieces) {
      // The account changed meanwhile: this run belongs to the former one.
      if (_read(currentUserIdProvider) != userId) return null;
      final same = pieces.where((p) => p.isAnyOf({entry.id})).toList();
      final now = PlayedPiece.joining(
        same,
        entry: entry,
        instrument: isPercussion ? AppInstrument.drums : AppInstrument.keyboard,
        playedAt: _read(nowFnProvider)(),
        best: score,
      );
      return [
        now,
        for (final p in pieces)
          if (!same.contains(p)) p,
      ].take(limit).toList(growable: false);
    });
    return _show(userId, after: written);
  }

  /// Replaces the stored pieces with [next] of them, null to leave them. One change
  /// after the other: a start and its score must not overwrite each other. From the
  /// storage, not the state: an erasure empties the storage first, and what it
  /// forgot must not be written again.
  Future<bool> _change(
    String? userId,
    List<PlayedPiece>? Function(List<PlayedPiece> pieces) next,
  ) {
    final change = _writes.then((_) async {
      try {
        final pieces = await _stored(userId);
        final changed = next(pieces);
        if (changed == null || listEquals(changed, pieces)) return false;
        await _read(preferencesServiceProvider).setString(
          recentPiecesKey(userId),
          jsonEncode([for (final p in changed) _toJson(p)]),
        );
        return true;
      } catch (e) {
        // This one is lost, the next ones are not: the chain goes on.
        debugPrint('played pieces not kept ($e)');
        return false;
      }
    });
    _writes = change;
    return change;
  }

  /// Shows what is stored once [after] changed it, unless the account did too.
  Future<void> _show(String? userId, {required Future<bool> after}) async {
    if (!await after) return;
    try {
      await future;
      final pieces = await _stored(userId);
      if (_read(currentUserIdProvider) == userId) state = AsyncData(pieces);
    } catch (e) {
      debugPrint('played pieces not shown ($e)');
    }
  }

  Future<List<PlayedPiece>> _stored(String? userId) async => _decode(
    await _read(preferencesServiceProvider).getString(recentPiecesKey(userId)),
  );

  static Map<String, dynamic> _toJson(PlayedPiece p) => {
    'entry': catalogEntryToJson(p.entry),
    if (p.otherIds.isNotEmpty) 'otherIds': p.otherIds.toList(),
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
            otherIds: {...?(j['otherIds'] as List?)?.cast<String>()},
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

/// The best score of each piece, from 0 to 100, under every id it is known by. A
/// piece never finished as a whole has none.
@riverpod
Map<String, int> bestScores(Ref ref) {
  final pieces = ref.watch(recentPiecesProvider);
  return {
    // While they are read again, they may be those of another account.
    if (!pieces.isLoading)
      for (final piece in pieces.valueOrNull ?? const <PlayedPiece>[])
        if (piece.best case final best?)
          for (final id in piece.ids) id: best.round(),
  };
}

@riverpod
Future<List<PlayedPiece>> recentPiecesOfInstrument(Ref ref) async {
  final instrument = ref.watch(effectiveInstrumentContextProvider);
  final pieces = await ref.watch(recentPiecesProvider.future);
  return [
    for (final p in pieces)
      if (p.instrument == instrument) p,
  ];
}
