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

/// The collections of a score, to be compared with
/// `design/music/project/Refonte-collection{,-enlevee,-dix,-ajouter-dix}-*`.
/// The rail of the menu is not there. Tagged `golden` so the cross-platform
/// gate skips it; refresh with:
///   flutter test --tags golden test/screenshots/collection_screens_test.dart \
///     --update-goldens
@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/services/catalogue_filing_service.dart';
import 'package:music/services/score_upload_service.dart';
import 'package:music/state/app_theme_choice.dart';
import 'package:music/state/score_catalog.dart';

import '../support/hub_harness.dart';
import '../support/prefs_fakes.dart';

const _names = [
  'Concert de juin',
  'Pour Léa',
  'Échauffements',
  'Récital de printemps',
  'À quatre mains',
  'Noël',
  'Valses',
  'Fêtes de famille',
  'À retravailler',
  'Mes préférées',
];

ContributedScore _score(
  String id,
  String title,
  String notes,
  int collections,
) => ContributedScore(
  id: id,
  level: PracticeLevel.beginner,
  createdAt: DateTime.utc(2026, 5),
  measureCount: 4,
  timeSig: '3/4',
  keyFifths: 0,
  title: title,
  openingNotes: '1 G2 0 3/4 $notes',
  collectionIds: [for (var i = 0; i < collections; i++) 'c$i'],
);

/// Chooses the first collection among the filters.
final _first = [
  find.byKey(const Key('hub-filters')),
  find.byKey(const Key('hub-shelf-c0')),
  find.byKey(const Key('hub-filters-apply')),
];

void main() {
  WidgetsApp.debugAllowBannerOverride = false;
  final presses = <String, List<Finder>>{
    'rangee-panneau': _first.take(2).toList(),
    'collection': _first,
    'collection-enlevee': [..._first, find.byKey(const Key('hub-take-out'))],
    'collection-dix': [],
    'collection-ajouter-dix': [find.byKey(const Key('hub-file'))],
    'collection-renommer': [
      find.byKey(const Key('hub-filters')),
      find.byKey(const Key('hub-collections')),
      find.byIcon(Icons.edit_outlined),
    ],
    'collection-supprimer-catalogue': [
      find.byKey(const Key('hub-filters')),
      find.byKey(const Key('hub-collections')),
      find.byTooltip('Supprimer'),
    ],
  };
  for (final MapEntry(key: name, value: buttons) in presses.entries) {
    for (final (format, size) in [
      ('mobile', hubPhone),
      ('tablette', hubTablet),
    ]) {
      for (final theme in [AppThemeChoice.dark, AppThemeChoice.light]) {
        final light = theme == AppThemeChoice.light ? 'clair-' : '';
        final file = 'Refonte-$name-$light$format';
        testWidgets(file, (tester) async {
          final many = name.endsWith('dix') ? 10 : 1;
          final filing = FakeHubFiling();
          if (name.endsWith('catalogue')) {
            for (final id in ['k1', 'k2']) {
              await filing.add(
                'c0',
                CatalogEntry(
                  id: id,
                  catalogId: id,
                  title: id,
                  composer: '',
                  level: PracticeLevel.beginner,
                ),
              );
            }
          }
          final container = hubContainer(
            overrides: [
              catalogueFilingServiceProvider.overrideWithValue(filing),
            ],
            uploads: FakeHubUploads(
              mine: [
                _score(
                  'u1',
                  'Valse du dimanche',
                  'G4/4 B4/4 D5/4 | C5/4 A4/4 F4/4',
                  many,
                ),
                _score(
                  'u2',
                  'Petit matin',
                  'E4/4 G4/4 A4/4 | E4/4 D4/4 C4/4',
                  1,
                ),
              ],
              collections: [
                for (final (i, name) in _names.take(many).indexed)
                  ScoreCollection(
                    id: 'c$i',
                    name: name,
                    createdAt: DateTime.utc(2026),
                  ),
              ],
            ),
            preferences: FakePreferencesService({'app_theme': theme.name}),
          );
          await pumpHub(
            tester,
            container,
            size: size,
            locale: const Locale('fr'),
          );
          await tester.tap(find.text('Mes partitions'));
          await settleHub(tester);
          for (final button in buttons) {
            await tester.tap(
              button.evaluate().isEmpty
                  ? find.byKey(const Key('hub-pill-collection'))
                  : button,
            );
            await settleHub(tester);
          }
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('shots/$file.png'),
          );
          await tester.pump(const Duration(seconds: 10));
        });
      }
    }
  }
}
