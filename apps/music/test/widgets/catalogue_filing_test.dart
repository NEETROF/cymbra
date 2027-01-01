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

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/services/catalog_service.dart';
import 'package:music/services/catalogue_filing_service.dart';
import 'package:music/services/score_upload_service.dart';
import 'package:music/state/catalog_search_notifier.dart';
import 'package:music/state/saved_catalog_scores.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/widgets/collection_bar.dart';

import '../support/hub_harness.dart';

ScoreCollection _c(String id, String name) =>
    ScoreCollection(id: id, name: name, createdAt: DateTime.utc(2026));

const _hit = CatalogHit(
  id: 'k1',
  license: 'cc0',
  source: 'mutopia',
  title: 'Lettre à Élise',
  composer: 'Beethoven',
  level: PracticeLevel.intermediate,
  tempoBpm: 72,
  minNoteValue: 16,
  hasPreview: true,
);

/// A server that files what it is told, the last filed first.
class _Filing implements CatalogueFilingService {
  List<CatalogEntry> _all = const [];

  @override
  Future<List<CatalogEntry>> list() async => _all;

  @override
  Future<void> add(String collectionId, CatalogEntry piece) async =>
      _change(piece, (ids) => {collectionId, ...ids});

  @override
  Future<void> remove(String collectionId, CatalogEntry piece) async =>
      _change(piece, (ids) => ids.difference({collectionId}));

  void _change(CatalogEntry piece, Set<String> Function(Set<String>) change) {
    final before = _all.where((e) => e.id == piece.id).firstOrNull;
    final ids = change({...?before?.collectionIds});
    _all = [
      if (ids.isNotEmpty) piece.filedIn([...ids]),
      for (final e in _all)
        if (e.id != piece.id) e,
    ];
  }
}

void main() {
  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await settleHub(tester);
  }

  for (final (name, size) in [('phone', hubPhone), ('tablet', hubTablet)]) {
    testWidgets('a piece of the catalogue is filed and taken out, $name', (
      tester,
    ) async {
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      final catalog = FakeHubCatalog([_hit]);
      final c = hubContainer(
        catalog: catalog,
        uploads: FakeHubUploads(
          collections: [_c('c1', 'Chopin'), _c('c2', 'Etudes')],
        ),
        overrides: [
          catalogueFilingServiceProvider.overrideWithValue(
            _Filing(),
          ),
        ],
      );
      await pumpHub(tester, c, size: size);
      List<CatalogEntry> shown() => c.read(catalogSearchProvider).entries;
      final search = c.read(catalogSearchProvider.notifier);

      // Filed from the catalogue, without becoming a favourite.
      await tap(tester, find.byKey(const Key('hub-file')));
      await tap(tester, find.byKey(const Key('collection-c1')));
      await tap(tester, find.byKey(const Key('collection-file')));
      expect(tester.takeException(), isNull);
      expect(find.text(l10n.collectionsFiled('Chopin')), findsOneWidget);
      expect(catalog.saved, isEmpty);

      // It stands under "All" and in its collection only.
      search.setMyScoresOnly(true);
      await settleHub(tester);
      expect(shown().map((e) => e.catalogId), ['k1']);
      expect(find.byKey(const Key('hub-take-out')), findsNothing);
      search.goTo(CatalogPlace.favorites);
      await settleHub(tester);
      expect(shown(), isEmpty);
      search.showCollection('c2');
      await settleHub(tester);
      expect(shown(), isEmpty);
      expect(find.text(l10n.catalogueSee), findsOneWidget);
      search.showCollection('c1');
      await settleHub(tester);
      expect(shown().map((e) => e.catalogId), ['k1']);
      expect(shown().single.hasPreview, isTrue);

      // Taken out of its last collection, it leaves "All" as well.
      await tap(tester, find.byKey(const Key('hub-take-out')));
      expect(shown(), isEmpty);
      search.goTo(CatalogPlace.mine);
      await settleHub(tester);
      expect(shown(), isEmpty);

      // And the message puts it back.
      await tap(tester, find.text(l10n.commonCancel));
      expect(shown().map((e) => e.catalogId), ['k1']);
      await tester.pump(const Duration(seconds: 10));
    });
  }

  // A piece filed only there leaves; a favourite, or one filed elsewhere, stays.
  for (final (name, ids, saved, leaves) in [
    ('filed nowhere else', ['c1'], false, true),
    ('a favourite', ['c1'], true, false),
    ('in another collection', ['c1', 'c2'], false, false),
  ]) {
    testWidgets('deleting its collection says where a piece goes, $name', (
      tester,
    ) async {
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      final catalog = FakeHubCatalog([_hit]);
      if (saved) catalog.saved.add('k1');
      final filing = FakeHubFiling();
      for (final id in ids) {
        await filing.add(id, catalogEntryFromHit(_hit));
      }
      final c = hubContainer(
        catalog: catalog,
        uploads: FakeHubUploads(
          collections: [_c('c1', 'Chopin'), _c('c2', 'Etudes')],
        ),
        overrides: [catalogueFilingServiceProvider.overrideWithValue(filing)],
      );
      await pumpHub(tester, c, size: hubTablet);
      unawaited(
        showCollectionManager(
          tester.element(find.byKey(const Key('hub-file'))),
        ),
      );
      await settleHub(tester);
      await tap(
        tester,
        find.descendant(
          of: find.byKey(const Key('collection-c1')),
          matching: find.byTooltip(l10n.collectionsDelete),
        ),
      );
      expect(
        find.text(
          leaves
              ? l10n.collectionsDeleteLeaves(1)
              : l10n.collectionsDeleteText(1),
        ),
        findsOneWidget,
      );
    });
  }

  testWidgets('a favourite stays under "All" out of its last collection', (
    tester,
  ) async {
    final catalog = FakeHubCatalog([_hit])..saved.add('k1');
    final service = _Filing();
    final c = hubContainer(
      catalog: catalog,
      uploads: FakeHubUploads(collections: [_c('c1', 'Chopin')]),
      overrides: [catalogueFilingServiceProvider.overrideWithValue(service)],
    );
    await pumpHub(tester, c);
    await tap(tester, find.byKey(const Key('hub-file')));
    await tap(tester, find.byKey(const Key('collection-c1')));
    await tap(tester, find.byKey(const Key('collection-file')));
    final search = c.read(catalogSearchProvider.notifier)
      ..setMyScoresOnly(true);
    await settleHub(tester);
    expect(c.read(catalogSearchProvider).entries, hasLength(1));
    search.showCollection('c1');
    await settleHub(tester);
    await tap(tester, find.byKey(const Key('hub-take-out')));
    search.goTo(CatalogPlace.mine);
    await settleHub(tester);
    expect(c.read(catalogSearchProvider).entries, hasLength(1));
    await tester.pump(const Duration(seconds: 10));
  });
}
