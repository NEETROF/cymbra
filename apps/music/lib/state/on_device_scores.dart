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
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/offline_score_cache.dart';
import 'catalog_search_notifier.dart';
import 'favorite_scores.dart';
import 'recent_pieces.dart';
import 'score_catalog.dart';

part 'on_device_scores.g.dart';

/// What can be played without a network, for the current instrument: the
/// favourites and the pieces played that are kept on this device, then the
/// pieces included in the app.
@riverpod
Future<List<CatalogEntry>> onDeviceScores(Ref ref) async {
  final instrument = ref.watch(catalogInstrumentProvider);
  final included = ref.watch(scoreCatalogProvider);
  var kept = const <CatalogEntry>[];
  try {
    final playable = await ref.watch(offlinePlayableIdsProvider.future);
    final favorites = await ref.watch(favoriteScoresProvider.future);
    kept = [
      for (final e in favorites)
        if (playable.contains(e.id)) e,
    ];
  } catch (_) {
    // No list kept on this device yet: the included pieces are still there.
  }
  var played = const <CatalogEntry>[];
  try {
    played = await ref.watch(playedOnDeviceProvider.future);
  } catch (_) {
    // The rest can be played all the same.
  }
  final seen = <String>{};
  return [
    for (final e in [...kept, ...played, ...included])
      if (isOfInstrument(e, instrument) && seen.add(e.id)) e,
  ];
}

/// The pieces played whose copy is on this device, latest first.
@riverpod
Future<List<CatalogEntry>> playedOnDevice(Ref ref) async {
  final cache = ref.watch(offlineScoreCacheProvider);
  return [
    for (final PlayedPiece(:entry) in await ref.watch(
      recentPiecesProvider.future,
    ))
      if (offlineCacheKeyFor(entry) case final key? when await cache.has(key))
        entry,
  ];
}
