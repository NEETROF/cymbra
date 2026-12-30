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
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:music/services/catalog_service.dart';
import 'package:music/services/offline_score_cache.dart';
import 'package:music/services/play_sync_service.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/services/score_upload_service.dart';
import 'package:music/state/favorites_index_store.dart';
import 'package:music/state/music_data_epoch.dart';
import 'package:music/state/on_device_scores.dart';
import 'package:music/state/playable_now.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/state/session_notifier.dart';

import '../support/prefs_fakes.dart';
@GenerateNiceMocks([
  MockSpec<CatalogService>(),
  MockSpec<PlaySyncService>(),
  MockSpec<ScoreUploadService>(),
])
import 'playable_now_test.mocks.dart';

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

  group('after an erasure of the Music data', () {
    late InMemoryOfflineScoreCache cache;

    setUp(() async {
      cache = InMemoryOfflineScoreCache();
      await cache.write('catalog:kept', Uint8List(1), etag: 'e');
    });

    Future<List<String>> ids(ProviderContainer c) async => [
      for (final e in await c.read(playableNowProvider.future)) e.id,
    ];

    test('an erased favourite is no longer offered', () async {
      final catalog = MockCatalogService();
      final upload = MockScoreUploadService();
      final store = FavoritesIndexStore(FakePreferencesService());
      when(upload.listMyScores()).thenAnswer((_) async => const []);
      when(catalog.listSaved()).thenAnswer(
        (_) async => const [
          CatalogHit(
            id: 'kept',
            title: 'Kept',
            composer: '',
            level: PracticeLevel.beginner,
            license: 'CC-BY-4.0',
            source: 'pdmx',
          ),
        ],
      );
      final c = ProviderContainer(
        overrides: [
          catalogServiceProvider.overrideWithValue(catalog),
          scoreUploadServiceProvider.overrideWithValue(upload),
          canUseOnlineServicesProvider.overrideWithValue(true),
          currentUserIdProvider.overrideWithValue('u1'),
          offlineScoreCacheProvider.overrideWithValue(cache),
          favoritesIndexStoreProvider.overrideWithValue(store),
          preferencesServiceProvider.overrideWithValue(
            FakePreferencesService(),
          ),
          playSyncServiceProvider.overrideWithValue(MockPlaySyncService()),
          scoreCatalogProvider.overrideWithValue([_included('own')]),
        ],
      );
      addTearDown(c.dispose);
      c.listen(playableNowProvider, (_, _) {});
      expect(await ids(c), ['catalog-kept', 'own']);

      // What the erasure does: the server first, then this device.
      when(catalog.listSaved()).thenAnswer((_) async => const []);
      await cache.sweep(const {});
      await store.write('u1', const []);
      c.read(musicDataEpochProvider.notifier).bump();

      expect(await ids(c), ['own']);
    });

    test('the copies are looked at again', () async {
      final c = ProviderContainer(
        overrides: [
          onDeviceScoresProvider.overrideWith(
            (_) async => [_kept('kept'), _included('own')],
          ),
          offlineScoreCacheProvider.overrideWithValue(cache),
        ],
      );
      addTearDown(c.dispose);
      c.listen(playableNowProvider, (_, _) {});
      expect(await ids(c), ['kept', 'own']);

      await cache.sweep(const {});
      c.read(musicDataEpochProvider.notifier).bump();
      expect(await ids(c), ['own']);
    });
  });
}
