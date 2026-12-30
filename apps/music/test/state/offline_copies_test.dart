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
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:music/services/auth_service.dart';
import 'package:music/services/catalog_service.dart';
import 'package:music/services/connectivity_service.dart';
import 'package:music/services/offline_score_cache.dart';
import 'package:music/services/score_upload_service.dart';
import 'package:music/state/catalog_search_notifier.dart';
import 'package:music/state/favorite_scores.dart';
import 'package:music/state/instrument_context.dart';
import 'package:music/state/offline_copies.dart';
import 'package:music/state/on_device_scores.dart';
import 'package:music/state/recent_pieces.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/state/session_notifier.dart';

@GenerateNiceMocks([
  MockSpec<CatalogService>(),
  MockSpec<ConnectivityService>(),
  MockSpec<ScoreUploadService>(),
])
import 'offline_copies_test.mocks.dart';

CatalogEntry _entry(String id) => CatalogEntry(
  id: 'catalog-$id',
  title: id,
  composer: '',
  level: PracticeLevel.beginner,
  catalogId: id,
);

PlayedPiece _played(String id, {bool place = false, bool chosen = false}) =>
    PlayedPiece(
      entry: _entry(id),
      instrument: AppInstrument.keyboard,
      playedAt: DateTime(2026, 12),
      holdsPlace: place,
      onlyChosen: chosen,
    );

class _Pieces extends RecentPieces {
  _Pieces(this._pieces);

  final List<PlayedPiece> _pieces;

  @override
  Future<List<PlayedPiece>> build() async => _pieces;
}

void main() {
  late InMemoryOfflineScoreCache cache;
  late MockCatalogService catalog;
  late MockConnectivityService connectivity;
  late StreamController<void> online;

  setUp(() {
    cache = InMemoryOfflineScoreCache();
    catalog = MockCatalogService();
    connectivity = MockConnectivityService();
    online = StreamController<void>.broadcast(sync: true);
    addTearDown(online.close);
    when(connectivity.onOnline).thenAnswer((_) => online.stream);
    when(connectivity.isDefinitelyOffline()).thenAnswer((_) async => false);
    when(catalog.dailyAccess()).thenAnswer((_) async => null);
    when(catalog.fetchScoreBytes(any)).thenAnswer(
      (_) async => ScoreBytesResult(data: Uint8List(1), etag: 'new'),
    );
  });

  Future<void> seed(Iterable<String> ids) async {
    for (final id in ids) {
      await cache.write('catalog:$id', Uint8List(1), etag: 'e');
    }
  }

  Future<ProviderContainer> run({
    List<PlayedPiece> pieces = const [],
    Future<List<CatalogEntry>> Function()? favorites,
    CatalogEntry? open,
    bool signedIn = true,
  }) async {
    final c = ProviderContainer(
      overrides: [
        canUseOnlineServicesProvider.overrideWithValue(signedIn),
        offlineScoreCacheProvider.overrideWithValue(cache),
        catalogServiceProvider.overrideWithValue(catalog),
        scoreUploadServiceProvider.overrideWithValue(MockScoreUploadService()),
        connectivityServiceProvider.overrideWithValue(connectivity),
        recentPiecesProvider.overrideWith(() => _Pieces(pieces)),
        favoriteScoresProvider.overrideWith(
          (_) => favorites == null ? Future.value(const []) : favorites(),
        ),
      ],
    );
    addTearDown(c.dispose);
    if (open != null) c.read(selectedScoreProvider.notifier).select(open);
    c.listen(offlineCopiesProvider, (_, _) {});
    await c.read(offlineCopiesProvider.future);
    return c;
  }

  test('places, favourites and played pieces stay, the others leave', () async {
    await seed(['place', 'favourite', 'played', 'open', 'other']);
    await run(
      pieces: [_played('place', place: true), _played('played')],
      favorites: () async => [_entry('favourite')],
      open: _entry('open'),
    );
    expect(await cache.has('catalog:other'), isFalse);
    for (final id in ['place', 'favourite', 'played', 'open']) {
      expect(await cache.has('catalog:$id'), isTrue, reason: id);
    }
    verifyNever(catalog.fetchScoreBytes(any));
  });

  test('of more than 200 played pieces, the oldest leaves', () {
    final pieces = [
      _played('chosen', place: true, chosen: true),
      for (var i = 0; i < playedCopiesKept; i++) _played('$i'),
      _played('oldest'),
      _played('old place', place: true),
    ];
    final kept = copiesOfPlayed(pieces);
    expect(kept, hasLength(playedCopiesKept + 2));
    expect(kept, contains('catalog:old place'));
    expect(kept, isNot(contains('catalog:oldest')));
  });

  test('nothing leaves while the favourites are unknown', () async {
    await seed(['other']);
    await run(
      pieces: [_played('place', place: true)],
      favorites: () async => throw AuthException(AuthError.unavailable),
    );
    expect(await cache.has('catalog:other'), isTrue);
    expect(await cache.has('catalog:place'), isTrue, reason: 'downloaded');
  });

  test('a missing piece in progress is downloaded, a played one not', () async {
    await run(pieces: [_played('place', place: true), _played('played')]);
    expect((await cache.read('catalog:place'))!.etag, 'new');
    expect(await cache.has('catalog:played'), isFalse);
  });

  test('a failure is silent and tried again with the network', () async {
    when(
      catalog.fetchScoreBytes(any),
    ).thenThrow(AuthException(AuthError.unavailable));
    final c = await run(
      pieces: [_played('a', place: true), _played('b', place: true)],
    );
    verify(catalog.fetchScoreBytes(any)).called(2);
    expect(c.read(offlineCopiesProvider).hasError, isFalse);

    when(catalog.fetchScoreBytes(any)).thenAnswer(
      (_) async => ScoreBytesResult(data: Uint8List(1), etag: 'new'),
    );
    online.add(null);
    await c.read(offlineCopiesProvider.future);
    expect(await cache.has('catalog:a'), isTrue);
    expect(await cache.has('catalog:b'), isTrue);
  });

  test('nothing is asked for offline, nor for a guest', () async {
    when(connectivity.isDefinitelyOffline()).thenAnswer((_) async => true);
    await run(pieces: [_played('place', place: true)]);
    await seed(['other']);
    await run(pieces: [_played('place', place: true)], signedIn: false);
    verifyNever(catalog.fetchScoreBytes(any));
    expect(await cache.has('catalog:other'), isTrue);
  });

  test('a download never spends what the player may open today', () async {
    when(catalog.dailyAccess()).thenAnswer(
      (_) async => const CatalogAccessState(
        enabled: true,
        locked: false,
        freeQuota: 3,
        freeUsed: 1,
        resetsAtMs: 0,
        daySlotCost: 10,
        spendableBalance: 0,
        subscriber: false,
        openedToday: ['opened'],
      ),
    );
    await run(
      pieces: [_played('new', place: true), _played('opened', place: true)],
    );
    expect(await cache.has('catalog:new'), isFalse);
    expect(await cache.has('catalog:opened'), isTrue);
  });

  test('what is played stays playable without a network', () async {
    await seed(['favourite', 'played']);
    final c = ProviderContainer(
      overrides: [
        offlineScoreCacheProvider.overrideWithValue(cache),
        catalogInstrumentProvider.overrideWithValue(null),
        scoreCatalogProvider.overrideWithValue(const []),
        recentPiecesProvider.overrideWith(
          () => _Pieces([
            _played('played'),
            _played('favourite'),
            _played('absent'),
          ]),
        ),
        favoriteScoresProvider.overrideWith((_) async => [_entry('favourite')]),
      ],
    );
    addTearDown(c.dispose);
    c.listen(onDeviceScoresProvider, (_, _) {});
    expect(
      [for (final e in await c.read(onDeviceScoresProvider.future)) e.title],
      ['favourite', 'played'],
    );
  });
}
