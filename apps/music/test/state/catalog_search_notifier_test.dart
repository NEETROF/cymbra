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

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/services/catalog_service.dart';
import 'package:music/services/score_upload_service.dart';
import 'package:music/state/catalog_search_notifier.dart';
import 'package:music/state/contributed_scores.dart';
import 'package:music/state/instrument_context.dart';
import 'package:music/state/music_data_epoch.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/state/score_collections.dart';

import '../support/hub_harness.dart';

CatalogHit _hit(
  String id,
  String title,
  String composer, [
  PracticeLevel level = PracticeLevel.beginner,
]) => CatalogHit(
  id: id,
  title: title,
  composer: composer,
  level: level,
  license: 'CC-BY-4.0',
  source: 'pdmx',
);

List<CatalogHit> _corpus() => [
  _hit('c1', 'Clair de Lune', 'Claude Debussy', PracticeLevel.intermediate),
  _hit('c2', 'Gymnopedie', 'Erik Satie'),
  _hit('c3', 'Prelude', 'Claude Debussy', PracticeLevel.advanced),
];

ContributedScore _upload(
  String id,
  String title, {
  String composer = 'Me',
  ScoreInstrument? instrument,
  int? tempo,
  bool favorite = true,
  List<String> collections = const [],
}) => ContributedScore(
  id: id,
  level: PracticeLevel.beginner,
  createdAt: DateTime.utc(2026, 5),
  measureCount: 4,
  timeSig: '4/4',
  keyFifths: 0,
  title: title,
  composer: composer,
  instrument: instrument,
  tempoBpm: tempo,
  favorite: favorite,
  collectionIds: collections,
);

ProviderContainer _container(
  FakeHubCatalog catalog, {
  List<ContributedScore> uploads = const [],
  AppInstrument? instrument,
  bool offline = false,
}) {
  final c = hubContainer(
    catalog: catalog,
    uploads: FakeHubUploads(mine: uploads),
    instrument: instrument,
    offline: offline,
  );
  // Kept alive between two reads.
  final sub = c.listen(catalogSearchProvider, (_, _) {});
  addTearDown(sub.close);
  return c;
}

/// Waits for the answer to the last change; the first pause covers the time left
/// to finish typing.
Future<CatalogSearchState> _settled(ProviderContainer c) async {
  await Future<void>.delayed(const Duration(milliseconds: 340));
  for (var i = 0; i < 30; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
    final s = c.read(catalogSearchProvider);
    if (!s.loading && !s.loadingMore) return s;
  }
  return c.read(catalogSearchProvider);
}

List<String> _ids(CatalogSearchState s) => [
  for (final e in s.entries) e.catalogId ?? e.contributedId ?? e.id,
];

void main() {
  test(
    'the first list is the whole catalogue, its first piece chosen',
    () async {
      final s = await _settled(_container(FakeHubCatalog(_corpus())));
      expect(_ids(s), ['c1', 'c2', 'c3']);
      expect(s.selected?.catalogId, 'c1');
      expect(s.displayCount, 3);
    },
  );

  test('composer and level narrow the list together', () async {
    final c = _container(FakeHubCatalog(_corpus()));
    await _settled(c);
    c
        .read(catalogSearchProvider.notifier)
        .setCriteria(
          const CatalogCriteria(
            author: 'Claude Debussy',
            level: PracticeLevel.advanced,
          ),
        );
    expect(_ids(await _settled(c)), ['c3']);
  });

  test('the next page is added to the first', () async {
    final c = _container(
      FakeHubCatalog([
        for (var i = 0; i < 22; i++) _hit('id$i', 'Piece $i', 'Composer'),
      ]),
    );
    final first = await _settled(c);
    expect(first.entries, hasLength(20));
    expect(first.hasMore, isTrue);
    await c.read(catalogSearchProvider.notifier).loadMore();
    final s = await _settled(c);
    expect(s.entries, hasLength(22));
    expect(s.hasMore, isFalse);
  });

  test('the shelf holds the uploads, searched word by word', () async {
    final c = _container(
      FakeHubCatalog(_corpus()),
      uploads: [
        _upload('u1', 'La Lettre à Élise', composer: 'Beethoven'),
        _upload('u2', 'Nocturne Op. 29', composer: 'Chopin'),
      ],
    );
    await _settled(c);
    final search = c.read(catalogSearchProvider.notifier)
      ..setMyScoresOnly(true);
    final s = await _settled(c);
    expect(s.myScoresOnly, isTrue);
    expect(_ids(s), ['u1', 'u2']);
    search.setQuery('beethoven elise');
    expect(_ids(await _settled(c)), ['u1']);
    search.setQuery('op 9');
    expect(_ids(await _settled(c)), isEmpty);
  });

  test('the shelf shows the favourites or one collection', () async {
    final catalog = FakeHubCatalog(_corpus())..saved.add('c2');
    final c = _container(
      catalog,
      uploads: [
        _upload('u1', 'Waltz', favorite: false, collections: ['k1']),
        _upload('u2', 'Study'),
      ],
    );
    await _settled(c);
    final search = c.read(catalogSearchProvider.notifier)
      ..setMyScoresOnly(true);
    expect(_ids(await _settled(c)), ['u1', 'u2', 'c2']);
    search.goTo(CatalogPlace.favorites);
    expect(_ids(await _settled(c)), ['u2', 'c2']);
    search.showCollection('k1');
    expect(_ids(await _settled(c)), ['u1']);
    search.goTo(CatalogPlace.mine);
    expect(_ids(await _settled(c)), hasLength(3));
  });

  test('the shelf follows the filters the app can judge', () async {
    final c = _container(
      FakeHubCatalog(_corpus())..saved.add('c1'),
      uploads: [
        _upload('u1', 'Waltz', composer: 'Chopin', tempo: 60),
        _upload('u2', 'Study', composer: 'Czerny', tempo: 160),
      ],
    );
    await _settled(c);
    final search = c.read(catalogSearchProvider.notifier)
      ..setCriteria(const CatalogCriteria(level: PracticeLevel.beginner))
      ..goTo(CatalogPlace.mine);
    expect(_ids(await _settled(c)), ['u1', 'u2']);
    search.setCriteria(const CatalogCriteria(tempo: TempoBand.fast));
    expect(_ids(await _settled(c)), ['u2']);
    search.setCriteria(const CatalogCriteria(author: 'chopin'));
    expect(_ids(await _settled(c)), ['u1']);
    // Not told to the app: left out rather than emptying the shelf.
    search.setCriteria(const CatalogCriteria(chords: true));
    expect(_ids(await _settled(c)), ['u1', 'u2', 'c1']);
  });

  test('coming from another screen shows the whole shelf', () async {
    final c = _container(
      FakeHubCatalog(_corpus()),
      uploads: [
        _upload('u1', 'Waltz', favorite: false),
        _upload('u2', 'Etude'),
      ],
    );
    await _settled(c);
    final search = c.read(catalogSearchProvider.notifier)
      ..goTo(CatalogPlace.mine)
      ..goTo(CatalogPlace.favorites)
      ..setCriteria(const CatalogCriteria(level: PracticeLevel.advanced))
      ..setQuery('nothing');
    expect(_ids(await _settled(c)), isEmpty);
    search.setMyScoresOnly(true);
    final s = await _settled(c);
    expect(_ids(s), ['u1', 'u2']);
    expect((s.query, s.favoritesOnly), ('', false));
  });

  test('a quiet refresh that fails ends the search it replaced', () async {
    final catalog = FakeHubCatalog(_corpus());
    final c = _container(catalog);
    await _settled(c);
    final gate = Completer<void>();
    catalog.searches.clear();
    catalog
      ..gate = gate.future
      ..error = Exception('down');
    c
        .read(catalogSearchProvider.notifier)
        .setCriteria(const CatalogCriteria(level: PracticeLevel.beginner));
    expect(c.read(catalogSearchProvider).loading, isTrue);
    c.invalidate(myUploadsProvider);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(catalog.searches, hasLength(2));
    gate.complete();
    final s = await _settled(c);
    expect(s.loading, isFalse);
    expect(s.problem, CatalogProblem.outage);
  });

  test('a quiet refresh that fails leaves what is shown', () async {
    final catalog = FakeHubCatalog(_corpus());
    final c = _container(catalog);
    await _settled(c);
    catalog.error = Exception('down');
    c.invalidate(myUploadsProvider);
    final s = await _settled(c);
    expect(_ids(s), ['c1', 'c2', 'c3']);
    expect(s.problem, isNull);
  });

  test('trying again reads the collections too', () async {
    final uploads = FakeHubUploads(
      collections: [
        ScoreCollection(id: 'k1', name: 'June', createdAt: DateTime.utc(2026)),
      ],
    )..collectionsError = Exception('down');
    final c = hubContainer(uploads: uploads);
    addTearDown(c.listen(catalogSearchProvider, (_, _) {}).close);
    await _settled(c);
    expect(c.read(scoreCollectionsProvider).hasError, isTrue);
    uploads.collectionsError = null;
    await c.read(catalogSearchProvider.notifier).refresh();
    await _settled(c);
    expect(c.read(scoreCollectionsProvider).requireValue, hasLength(1));
  });

  test('a next page that failed is asked for by the player only', () async {
    final catalog = FakeHubCatalog([
      for (var i = 0; i < 22; i++) _hit('id$i', 'Piece $i', 'Composer'),
    ]);
    final c = _container(catalog);
    await _settled(c);
    final search = c.read(catalogSearchProvider.notifier);
    catalog.error = Exception('down');
    await search.fillScreen();
    catalog.error = null;
    await search.fillScreen();
    expect(c.read(catalogSearchProvider).entries, hasLength(20));
    await search.loadMore();
    expect(c.read(catalogSearchProvider).entries, hasLength(22));
  });

  test('a new upload comes in without a manual reload', () async {
    final uploads = FakeHubUploads();
    final c = hubContainer(
      catalog: FakeHubCatalog(_corpus()),
      uploads: uploads,
    );
    addTearDown(c.listen(catalogSearchProvider, (_, _) {}).close);
    expect(_ids(await _settled(c)), ['c1', 'c2', 'c3']);
    uploads.mine.add(_upload('u1', 'Fresh'));
    c.invalidate(myUploadsProvider);
    expect(_ids(await _settled(c)), ['u1', 'c1', 'c2', 'c3']);
  });

  test('a piece is kept, then given up, through the server', () async {
    final catalog = FakeHubCatalog(_corpus());
    final c = _container(catalog);
    final entry = (await _settled(c)).entries.first;
    final search = c.read(catalogSearchProvider.notifier);
    await search.toggleSave(entry);
    expect(catalog.saved, {'c1'});
    expect(c.read(catalogSearchProvider).isFavorite(entry), isTrue);
    await _settled(c);
    await search.toggleSave(entry);
    expect(catalog.saved, isEmpty);
    await _settled(c);
    expect(c.read(catalogSearchProvider).isFavorite(entry), isFalse);
  });

  test('the filters are sent, and removed one by one', () async {
    final catalog = FakeHubCatalog(_corpus());
    final c = _container(catalog, instrument: AppInstrument.keyboard);
    await _settled(c);
    final search = c.read(catalogSearchProvider.notifier)
      ..setCriteria(
        const CatalogCriteria(
          maxNoteValue: 8,
          maxAmbitusSemitones: 24,
          tempo: TempoBand.slow,
          chords: true,
          dotted: true,
        ),
      );
    await _settled(c);
    final sent = catalog.searches.last.filters;
    expect(sent.maxNoteValue, 8);
    expect(sent.maxAmbitusSemitones, 24);
    expect(sent.maxBpm, isNotNull);
    expect(sent.instrument, ScoreInstrument.keyboard);

    search.removeFilter(CatalogFilter.rhythm);
    await _settled(c);
    expect(catalog.searches.last.filters.maxNoteValue, isNull);
    expect(catalog.searches.last.filters.maxAmbitusSemitones, 24);

    search.clearFilters();
    await _settled(c);
    expect(catalog.searches.last.filters.maxAmbitusSemitones, isNull);
  });

  test('without drums, no instrument is asked for', () async {
    final catalog = FakeHubCatalog(_corpus());
    await _settled(_container(catalog));
    expect(catalog.searches.last.filters.instrument, isNull);
  });

  test(
    'each instrument has its own uploads, an unknown one under piano',
    () async {
      final uploads = [
        _upload('u1', 'Groove', instrument: ScoreInstrument.percussion),
        _upload('u2', 'Waltz', instrument: ScoreInstrument.keyboard),
        _upload('u3', 'Unknown'),
      ];
      for (final (instrument, ids) in [
        (AppInstrument.drums, ['u1']),
        (AppInstrument.keyboard, ['u2', 'u3']),
      ]) {
        final c = _container(
          FakeHubCatalog(const []),
          uploads: uploads,
          instrument: instrument,
        );
        c.read(catalogSearchProvider.notifier).setMyScoresOnly(true);
        expect(_ids(await _settled(c)), ids);
      }
    },
  );

  test('nothing found says what one filter less would give', () async {
    final c = _container(FakeHubCatalog(_corpus()));
    await _settled(c);
    final search = c.read(catalogSearchProvider.notifier)
      ..setQuery('clair')
      ..setCriteria(const CatalogCriteria(level: PracticeLevel.beginner));
    final s = await _settled(c);
    expect(s.isEmptyResult, isTrue);
    expect(s.withoutFilter?.filter, CatalogFilter.level);
    expect(s.withoutFilter?.total, 1);
    search.removeFilter(CatalogFilter.level);
    expect(_ids(await _settled(c)), ['c1']);
  });

  test('a failure is told apart: no network, or a server that fails', () async {
    for (final offline in [true, false]) {
      final catalog = FakeHubCatalog(_corpus(), error: Exception('down'));
      final c = _container(catalog, offline: offline);
      expect(
        (await _settled(c)).problem,
        offline ? CatalogProblem.offline : CatalogProblem.outage,
      );
      catalog.error = null;
      await c.read(catalogSearchProvider.notifier).refresh();
      final s = await _settled(c);
      expect(s.problem, isNull);
      expect(s.entries, hasLength(3));
    }
  });

  test(
    'erased data leaves the list, even when it cannot be read again',
    () async {
      for (final down in [false, true]) {
        final catalog = FakeHubCatalog(_corpus())..saved.add('c2');
        final uploads = FakeHubUploads(
          mine: [_upload('mine', 'Mine')],
          collections: [
            ScoreCollection(
              id: 'k1',
              name: 'Recital',
              createdAt: DateTime.utc(2026),
            ),
          ],
        );
        final c = hubContainer(catalog: catalog, uploads: uploads);
        addTearDown(c.listen(catalogSearchProvider, (_, _) {}).close);
        c.read(catalogSearchProvider.notifier).setMyScoresOnly(true);
        expect(_ids(await _settled(c)), ['mine', 'c2']);

        uploads.mine.clear();
        uploads.collections.clear();
        catalog.saved.clear();
        if (down) catalog.error = Exception('down');
        c.read(musicDataEpochProvider.notifier).bump();

        final s = await _settled(c);
        expect(_ids(s), down ? isEmpty : ['c1', 'c2', 'c3']);
        expect(s.savedIds, isEmpty);
        expect(await c.read(scoreCollectionsProvider.future), isEmpty);
      }
    },
  );
}
