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

/// The states of the catalogue, to be compared with the drawings of the same
/// name in `design/music/project`. The rail of the menu is not there. Tagged
/// `golden` so the cross-platform gate skips it; refresh with:
///   flutter test --tags golden test/screenshots/catalogue_screens_test.dart \
///     --update-goldens
@Tags(['golden'])
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/services/catalog_service.dart';
import 'package:music/services/catalogue_filing_service.dart';
import 'package:music/services/score_upload_service.dart';
import 'package:music/state/app_theme_choice.dart';
import 'package:music/state/instrument_context.dart';
import 'package:music/state/now_provider.dart';
import 'package:music/state/recent_pieces.dart';
import 'package:music/state/saved_catalog_scores.dart';

import '../support/drawn_catalogue.dart';
import '../support/hub_harness.dart';
import '../support/played_samples.dart';
import '../support/prefs_fakes.dart';
import '../support/screen_shots.dart';

/// What a drawing shows, and what is pressed to get there.
typedef _Scene = ({
  List<CatalogHit> pieces,
  FakeHubUploads? uploads,
  List<String> saved,
  List<String> filed,
  bool guest,
  bool offline,
  bool drums,
  List<PlayedPiece> played,
  void Function(FakeHubCatalog)? catalog,
  Future<void> Function(WidgetTester)? go,
});

_Scene _scene({
  List<CatalogHit>? pieces,
  FakeHubUploads? uploads,
  List<String> saved = const [],
  List<String> filed = const [],
  bool guest = false,
  bool offline = false,
  bool drums = false,
  List<PlayedPiece> played = const [],
  void Function(FakeHubCatalog)? catalog,
  Future<void> Function(WidgetTester)? go,
}) => (
  pieces: pieces ?? (drums ? drawnBeats : drawnPieces),
  uploads: uploads,
  saved: saved,
  filed: filed,
  guest: guest,
  offline: offline,
  drums: drums,
  played: played,
  catalog: catalog,
  go: go,
);

ScoreCollection _collection(String id, String name) =>
    ScoreCollection(id: id, name: name, createdAt: DateTime.utc(2026));

final _two = [
  _collection('c0', 'Concert de juin'),
  _collection('c1', 'Pour Léa'),
];

final _tuesday = DateTime(2026, 12, 15, 12);

final _played = [
  playedSample(
    'Menuet en sol',
    _tuesday,
    const [],
    mixed: mixedTries(_tuesday, drawnMinuet),
  ),
  playedSample(
    'Gymnopédie n° 1',
    _tuesday,
    const [],
    mixed: mixedTries(_tuesday, 'D41 D47 D52'),
  ),
  playedSample('Sonatine op. 36 n° 1', _tuesday, [66]),
  playedSample('Prélude en do majeur', _tuesday, [71]),
  playedSample(
    'Frère Jacques',
    _tuesday,
    const [],
    mixed: mixedTries(_tuesday, 'G20'),
  ),
  playedSample('Lettre à Élise', _tuesday, [94], mastered: true),
];

final _playedBeats = [
  for (final (title, tries) in const [
    ('Groove ouvert', 'P62 P85 42 48'),
    ('Disco', 'P55'),
    ('Autour des fûts', 'P15'),
    ('Rock basique', '82'),
    ('Marche', '35'),
  ])
    if (drawnBeats.any((h) => h.title == title))
      playedSample(
        title,
        _tuesday,
        const [],
        mixed: mixedTries(_tuesday, tries),
      ),
  for (final (title, score) in const [
    ('Premiers pas', 96),
    ('Pop à la noire', 92),
  ])
    if (drawnBeats.any((h) => h.title == title))
      playedSample(title, _tuesday, [score], mastered: true),
];

/// [all] with the piece [id] first: the one in the panel.
List<CatalogHit> _first(String id, List<CatalogHit> all) => [
  all.firstWhere((h) => h.id == id),
  ...all.where((h) => h.id != id),
];

Finder _key(String key) => find.byKey(Key(key));

/// Opens all the filters.
final _filters = find.byWidgetPredicate(
  (w) =>
      w.key == const Key('hub-filters') ||
      w.key == const Key('hub-all-filters'),
);

/// Presses each of [targets], a key or words on screen.
Future<void> Function(WidgetTester) _press(List<Object> targets) =>
    (tester) async {
      for (final target in targets) {
        final finder = switch (target) {
          final Finder f => f,
          final String text => find.text(text).first,
          _ => throw ArgumentError(target),
        };
        await tester.ensureVisible(finder);
        await tester.tap(finder);
        await settleHub(tester);
      }
    };

final _simple = {'Prélude en mi mineur', 'Jésus que ma joie demeure'};
final _simpleBeats = {'Rock basique', 'Autour des fûts'};

List<CatalogHit> _someWithoutNotes(List<CatalogHit> all, Set<String> names) => [
  for (final (i, h) in all.indexed)
    i == 0 || names.contains(h.id) ? withoutNotes(h) : h,
];

void main() {
  WidgetsApp.debugAllowBannerOverride = false;
  final waiting = Completer<void>();
  final manage = [_filters, _key('hub-collections')];
  final scenes = <String, _Scene Function()>{
    'catalogue': _scene,
    'batterie-catalogue': () => _scene(drums: true),
    'catalogue-scores': () =>
        _scene(pieces: _first('Menuet en sol', drawnPieces), played: _played),
    'titres-longs-catalogue': () => _scene(
      pieces: [
        for (final h in _first('Menuet en sol', drawnPieces)) longTitled(h),
      ],
      played: _played,
    ),
    'batterie-titres-longs-catalogue': () => _scene(
      drums: true,
      pieces: [for (final h in drawnBeats) longTitled(h)],
    ),
    'catalogue-une-main': () =>
        _scene(pieces: _first('Gymnopédie n° 1', drawnPieces), played: _played),
    'batterie-catalogue-partiel': () => _scene(
      drums: true,
      pieces: _first('Groove ouvert', drawnBeats),
      played: _playedBeats,
    ),
    'catalogue-simple': () =>
        _scene(pieces: _someWithoutNotes(drawnPieces, _simple)),
    'batterie-catalogue-simple': () => _scene(
      drums: true,
      pieces: _someWithoutNotes(drawnBeats, _simpleBeats),
    ),
    'catalogue-sans-compte': () => _scene(guest: true),
    'batterie-catalogue-sans-compte': () => _scene(guest: true, drums: true),
    'catalogue-filtres': () => _scene(
      uploads: FakeHubUploads(collections: _two),
      go: _press([_filters]),
    ),
    'catalogue-menu-niveau': () => _scene(go: _press([_key('hub-pill-level')])),
    'catalogue-menu-collection': () => _scene(
      uploads: FakeHubUploads(collections: _two),
      go: _press([_key('hub-pill-collection')]),
    ),
    'batterie-catalogue-menu-pieces': () =>
        _scene(drums: true, go: _press([_key('hub-pill-kit')])),
    'batterie-catalogue-filtres': () => _scene(
      drums: true,
      uploads: FakeHubUploads(collections: _two),
      go: _press([_filters]),
    ),
    'catalogue-compositeur': () => _scene(
      catalog: (c) => c.composers = const [
        ComposerSuggestion(name: 'Frédéric Chopin', author: 'Chopin'),
        ComposerSuggestion(name: 'Ernest Chausson', author: 'Chausson'),
        ComposerSuggestion(name: 'Cécile Chaminade', author: 'Chaminade'),
      ],
      go: (tester) async {
        await _press([_filters, _key('hub-filter-composer')])(tester);
        await tester.enterText(find.byType(TextField).last, 'ch');
        await settleHub(tester);
      },
    ),
    'rangee-filtre': () => _scene(
      go: _press([_filters, 'Intermédiaire', _key('hub-filters-apply')]),
    ),
    'etat-chargement': () => _scene(catalog: (c) => c.gate = waiting.future),
    'etat-panne': () => _scene(catalog: (c) => c.error = Exception('down')),
    'etat-hors': () =>
        _scene(offline: true, catalog: (c) => c.error = Exception('offline')),
    'etat-aucun': () => _scene(
      go: (tester) async {
        await _press([_filters, 'Débutant', _key('hub-filters-apply')])(tester);
        await tester.enterText(find.byType(TextField).first, 'chopin');
        await tester.pump(const Duration(milliseconds: 400));
        await settleHub(tester);
      },
    ),
    'etat-mes-vide': () => _scene(go: _press(['Mes partitions'])),
    'catalogue-mes-toutes': () => _scene(
      saved: const ['Menuet en sol', 'Gymnopédie n° 1', 'Arabesque n° 1'],
      uploads: FakeHubUploads(mine: drawnOwn(), collections: _two),
      go: _press(['Mes partitions']),
    ),
    'favoris': () => _scene(
      saved: const ['Menuet en sol', 'Gymnopédie n° 1', 'Arabesque n° 1'],
      uploads: FakeHubUploads(mine: drawnOwn(favorite: true)),
      go: _press(['Favoris']),
    ),
    'catalogue-ranger': () => _scene(
      uploads: FakeHubUploads(collections: _two),
      go: _press([_key('hub-file')]),
    ),
    'collection-ajouter': () => _scene(
      uploads: FakeHubUploads(mine: drawnOwn(), collections: _two),
      go: _press(['Mes partitions', _key('hub-file')]),
    ),
    'collection-gerer': () => _scene(
      uploads: FakeHubUploads(
        mine: drawnOwn(collections: const ['c0']),
        collections: _two,
      ),
      go: _press(['Mes partitions', ...manage]),
    ),
    'collection-vide': () => _scene(
      uploads: FakeHubUploads(mine: drawnOwn()),
      go: _press(['Mes partitions', ...manage]),
    ),
    'collection-nouvelle': () => _scene(
      uploads: FakeHubUploads(mine: drawnOwn(), collections: _two),
      go: _press(['Mes partitions', ...manage, _key('collection-new')]),
    ),
    'collection-melange': () => _scene(
      filed: const ['Lettre à Élise', 'Gymnopédie n° 1'],
      uploads: FakeHubUploads(
        mine: drawnOwn(collections: const ['c0']),
        collections: _two,
      ),
      go: _press([_filters, _key('hub-shelf-c0'), _key('hub-filters-apply')]),
    ),
    'collection-rien': () => _scene(
      uploads: FakeHubUploads(mine: drawnOwn(), collections: _two),
      go: _press([_filters, _key('hub-shelf-c0'), _key('hub-filters-apply')]),
    ),
    'proposer-partition': () => _scene(
      uploads: FakeHubUploads(mine: drawnOwn()),
      go: _press(['Mes partitions', _key('hub-propose')]),
    ),
    'proposer-partition-refusee': () => _scene(
      uploads: FakeHubUploads(mine: drawnOwn()),
      go: _press(['Mes partitions', 'Chanson d’hiver', _key('hub-propose')]),
    ),
  };
  for (final MapEntry(key: name, value: scene) in scenes.entries) {
    for (final shot in shots(
      phone: drawnPhone,
      tablet: hubTablet,
      computer: drawnComputer,
    )) {
      // A phone has one button for all the filters.
      if (shot.format == 'mobile' && name.contains('-menu-')) continue;
      final file = 'Refonte-$name-${shot.suffix}';
      testWidgets(file, (tester) async {
        await shot.on(() async {
          final s = scene();
          final catalog = FakeHubCatalog(
            s.pieces,
            total: s.catalog == null && s.go == null ? 1248 : null,
          )..saved.addAll(s.saved);
          s.catalog?.call(catalog);
          final filing = FakeHubFiling();
          for (final id in s.filed) {
            await filing.add(
              'c0',
              catalogEntryFromHit(s.pieces.firstWhere((h) => h.id == id)),
            );
          }
          final container = hubContainer(
            catalog: catalog,
            uploads: s.uploads,
            signedIn: !s.guest,
            offline: s.offline,
            instrument: s.drums ? AppInstrument.drums : AppInstrument.keyboard,
            preferences: FakePreferencesService({
              'app_theme': shot.light
                  ? AppThemeChoice.light.name
                  : AppThemeChoice.dark.name,
            }),
            overrides: <Override>[
              catalogueFilingServiceProvider.overrideWithValue(filing),
              if (s.played.isNotEmpty) ...[
                recentPiecesProvider.overrideWith(
                  () => SampleRecentPieces(s.played),
                ),
                nowFnProvider.overrideWithValue(() => playedNow),
              ],
            ],
          );
          await pumpHub(
            tester,
            container,
            size: shot.size,
            locale: const Locale('fr'),
          );
          await s.go?.call(tester);
          await expectShot(file);
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 10));
        });
      });
    }
  }
}
