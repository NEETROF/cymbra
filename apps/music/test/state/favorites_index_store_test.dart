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

import 'package:flutter_test/flutter_test.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/state/catalog_names.dart';
import 'package:music/state/favorites_index_store.dart';
import 'package:music/state/score_catalog.dart';

/// In-memory [PreferencesService] (plaintext, no platform channel).
class _FakePrefs implements PreferencesService {
  final Map<String, String> _m = {};
  @override
  Future<String?> getString(String key) async => _m[key];
  @override
  Future<void> setString(String key, String value) async => _m[key] = value;
  @override
  Future<void> remove(String key) async => _m.remove(key);
}

CatalogEntry _catalog(String id) => CatalogEntry(
  id: 'catalog-$id',
  title: 'Title $id',
  composer: 'Composer $id',
  level: PracticeLevel.intermediate,
  catalogId: id,
);

CatalogEntry _upload(String id) => CatalogEntry(
  id: 'contrib-$id',
  title: 'Upload $id',
  composer: 'Me',
  level: PracticeLevel.beginner,
  contributedId: id,
  uploaderHandle: 'me',
);

void main() {
  test('round-trips the metadata snapshot (no bytes) per user', () async {
    final store = FavoritesIndexStore(_FakePrefs());
    final entries = [_catalog('a'), _upload('b')];
    await store.write('u1', entries);

    final read = await store.read('u1');
    expect(read.map((e) => e.id), ['catalog-a', 'contrib-b']);
    expect(read[0].catalogId, 'a');
    expect(read[0].title, 'Title a');
    expect(read[0].level, PracticeLevel.intermediate);
    expect(read[1].contributedId, 'b');
    expect(read[1].uploaderHandle, 'me');
  });

  test('keeps the names of every language for offline use', () async {
    final store = FavoritesIndexStore(_FakePrefs());
    await store.write('u1', [
      const CatalogEntry(
        id: 'catalog-a',
        title: 'Für Elise',
        composer: 'Beethoven',
        level: PracticeLevel.beginner,
        catalogId: 'a',
        localizedNames: {
          'fr': LocalizedName(title: 'La Lettre à Élise'),
          'es': LocalizedName(title: 'Para Elisa', composer: 'L. v. Beethoven'),
        },
      ),
    ]);

    final entry = (await store.read('u1')).single;
    expect(entry.title, 'Für Elise');
    expect(entry.titleIn('fr'), 'La Lettre à Élise');
    expect(entry.titleIn('es'), 'Para Elisa');
    expect(entry.localizedNames['fr']!.composer, isNull);
    expect(entry.localizedNames['es']!.composer, 'L. v. Beethoven');
  });

  test('keeps what the card draws for offline use', () async {
    final store = FavoritesIndexStore(_FakePrefs());
    await store.write('u1', [
      const CatalogEntry(
        id: 'catalog-a',
        title: 'Rock basique',
        composer: 'Cymbra',
        level: PracticeLevel.beginner,
        catalogId: 'a',
        openingNotes: '1 P 0 4/4 G5x/8 G5x/8 & F4/4',
        timeSig: '4/4',
        tempoBpm: 92,
        instrument: ScoreInstrument.percussion,
      ),
      _catalog('b'),
    ]);

    final [drums, plain] = await store.read('u1');
    expect(drums.openingNotes, '1 P 0 4/4 G5x/8 G5x/8 & F4/4');
    expect(drums.timeSig, '4/4');
    expect(drums.tempoBpm, 92);
    expect(drums.instrument, ScoreInstrument.percussion);
    expect(plain.openingNotes, isNull);
    expect(plain.instrument, isNull);
  });

  test('reads a snapshot written before names were translated', () async {
    final prefs = _FakePrefs();
    await prefs.setString(
      'favorites-index:u1',
      '[{"id":"catalog-a","title":"Für Elise","composer":"Beethoven",'
          '"level":"beginner","catalogId":"a"}]',
    );
    final entry = (await FavoritesIndexStore(prefs).read('u1')).single;
    expect(entry.titleIn('fr'), 'Für Elise');
    expect(entry.localizedNames, isEmpty);
  });

  test('is scoped per user', () async {
    final store = FavoritesIndexStore(_FakePrefs());
    await store.write('u1', [_catalog('a')]);
    expect(await store.read('u2'), isEmpty);
  });

  test('an empty write clears the snapshot', () async {
    final store = FavoritesIndexStore(_FakePrefs());
    await store.write('u1', [_catalog('a')]);
    await store.write('u1', const []);
    expect(await store.read('u1'), isEmpty);
  });

  test('clear drops the snapshot', () async {
    final store = FavoritesIndexStore(_FakePrefs());
    await store.write('u1', [_catalog('a')]);
    await store.clear('u1');
    expect(await store.read('u1'), isEmpty);
  });

  test('an unreadable / corrupt snapshot degrades to empty', () async {
    final prefs = _FakePrefs();
    await prefs.setString('favorites-index:u1', 'not-json{');
    final store = FavoritesIndexStore(prefs);
    expect(await store.read('u1'), isEmpty);
  });
}
