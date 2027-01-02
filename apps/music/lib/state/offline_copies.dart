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
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderListenable;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/catalog_service.dart';
import '../services/connectivity_service.dart';
import '../services/offline_score_cache.dart';
import '../services/score_upload_service.dart';
import 'catalog_daily_access_notifier.dart';
import 'favorite_scores.dart';
import 'recent_pieces.dart';
import 'score_catalog.dart';
import 'session_notifier.dart';

part 'offline_copies.g.dart';

/// How many of the pieces played last are kept, besides the pieces in progress
/// and the favourites (change: add-music-practice-places).
const int playedCopiesKept = 200;

/// The cache keys of the copies [pieces], latest first, keep on the device.
Set<String> copiesOfPlayed(List<PlayedPiece> pieces) => {
  for (final p in pieces)
    if (p.holdsPlace) ?offlineCacheKeyFor(p.entry),
  ...[
    for (final p in pieces)
      if (!p.onlyChosen) ?offlineCacheKeyFor(p.entry),
  ].take(playedCopiesKept),
};

/// Keeps on the device what can be played without a network: the pieces in
/// progress, the favourites and the last pieces played. The other copies leave,
/// and a piece in progress without one is downloaded.
///
/// Silent: what fails is tried again at the next change, or when the network
/// returns.
@Riverpod(keepAlive: true)
class OfflineCopies extends _$OfflineCopies {
  @override
  Future<void> build() async {
    if (!ref.watch(canUseOnlineServicesProvider)) return;
    var stale = false;
    ref.onDispose(() => stale = true);
    final online = ref
        .watch(connectivityServiceProvider)
        .onOnline
        .listen((_) => ref.invalidateSelf());
    ref.onDispose(online.cancel);
    // Both asked for before any wait: [ref] refuses once a change is on its way.
    final favoritesRead = _orNull(ref.watch(favoriteScoresProvider.future));
    final piecesRead = _orNull(ref.watch(recentPiecesProvider.future));
    final favorites = await favoritesRead;
    final pieces = await piecesRead;
    if (stale || pieces == null) return;
    // Without one of the lists, no copy can be said to be of no use.
    if (favorites != null) await _sweep(favorites, pieces);
    for (final piece in pieces) {
      if (stale) return;
      if (piece.holdsPlace) await _download(piece.entry);
    }
  }

  T _read<T>(ProviderListenable<T> provider) => ref.container.read(provider);

  static Future<T?> _orNull<T>(Future<T> list) async {
    try {
      return await list;
    } catch (e) {
      debugPrint('offline copies: a list is missing ($e)');
      return null;
    }
  }

  Future<void> _sweep(List<CatalogEntry> favorites, List<PlayedPiece> pieces) {
    // The piece open now may be about to be played.
    final open = _read(selectedScoreProvider);
    return _read(offlineScoreCacheProvider).sweep({
      for (final entry in [...favorites, ?open]) ?offlineCacheKeyFor(entry),
      ...copiesOfPlayed(pieces),
    });
  }

  Future<void> _download(CatalogEntry entry) async {
    final key = offlineCacheKeyFor(entry);
    if (key == null) return;
    try {
      final cache = _read(offlineScoreCacheProvider);
      if (await cache.has(key)) return;
      if (await _read(connectivityServiceProvider).isDefinitelyOffline()) {
        return;
      }
      if (!await _isFree(entry)) return;
      final fetched = switch (entry.contributedId) {
        final id? => await _read(
          scoreUploadServiceProvider,
        ).fetchScoreBytes(id),
        null => await _read(
          catalogServiceProvider,
        ).fetchScoreBytes(entry.catalogId!),
      };
      final data = fetched.data;
      if (fetched.locked || data == null) return;
      await cache.write(key, data, etag: fetched.etag);
    } catch (e) {
      debugPrint('offline copy of ${entry.id} not downloaded ($e)');
    }
  }

  /// Whether reading [entry] takes nothing from what the player may open today:
  /// only the player spends it.
  Future<bool> _isFree(CatalogEntry entry) async {
    if (entry.contributedId != null) return true;
    final access = await _read(catalogDailyAccessProvider.future);
    return access == null ||
        !access.enabled ||
        access.openedToday.contains(entry.catalogId);
  }
}
