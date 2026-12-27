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

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/services/offline_score_cache.dart';
import 'package:music/state/on_device_scores.dart';
import 'package:music/state/playable_now.dart';
import 'package:music/state/score_catalog.dart';

CatalogEntry _kept(String id) => CatalogEntry(
  id: id,
  title: id,
  composer: '',
  level: PracticeLevel.beginner,
  catalogId: id,
);

CatalogEntry _included(String id) => CatalogEntry(
  id: id,
  title: id,
  composer: '',
  level: PracticeLevel.beginner,
  assetPath: 'assets/scores/$id.musicxml',
);

/// A file is there, but nothing comes out of it.
class _UnreadableCache extends InMemoryOfflineScoreCache {
  @override
  Future<CachedScore?> read(String entryKey) async => null;
}

void main() {
  Future<List<String>> playable(
    List<CatalogEntry> onDevice,
    OfflineScoreCache cache,
  ) async {
    final container = ProviderContainer(
      overrides: [
        onDeviceScoresProvider.overrideWith((_) async => onDevice),
        offlineScoreCacheProvider.overrideWithValue(cache),
      ],
    );
    addTearDown(container.dispose);
    return [
      for (final e in await container.read(playableNowProvider.future)) e.id,
    ];
  }

  test(
    'a readable copy and an included piece open without a network',
    () async {
      final cache = InMemoryOfflineScoreCache();
      await cache.write('catalog:kept', Uint8List(1), etag: 'e');
      expect(await playable([_kept('kept'), _included('own')], cache), [
        'kept',
        'own',
      ]);
    },
  );

  test('a copy that cannot be read is left out', () async {
    final cache = _UnreadableCache();
    await cache.write('catalog:kept', Uint8List(1), etag: 'e');
    expect(await playable([_kept('kept'), _included('own')], cache), ['own']);
  });

  test('four at most, in the order given', () async {
    expect(
      await playable([
        for (var i = 0; i < 6; i++) _included('$i'),
      ], InMemoryOfflineScoreCache()),
      ['0', '1', '2', '3'],
    );
  });

  test('nothing on this device', () async {
    expect(await playable(const [], InMemoryOfflineScoreCache()), isEmpty);
  });
}
