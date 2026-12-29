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

/// "Mes partitions" with a piece of the catalogue and a score the player added,
/// to be compared with `design/music/project/Refonte-catalogue-mes{,-garde}-*`.
/// The rail of the menu is not there. Tagged `golden` so the cross-platform
/// gate skips it; refresh with:
///   flutter test --tags golden test/screenshots/shelf_screens_test.dart \
///     --update-goldens
@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/services/catalog_service.dart';
import 'package:music/services/score_upload_service.dart';
import 'package:music/state/app_theme_choice.dart';
import 'package:music/state/score_catalog.dart';

import '../support/hub_harness.dart';
import '../support/prefs_fakes.dart';

void main() {
  WidgetsApp.debugAllowBannerOverride = false;
  for (final (piece, title) in [
    ('mes-garde', 'Lettre à Élise'),
    ('mes', 'Valse du dimanche'),
  ]) {
    for (final (format, size, theme) in [
      ('mobile', hubPhone, AppThemeChoice.dark),
      ('clair-tablette', hubTablet, AppThemeChoice.light),
    ]) {
      final file = 'Refonte-catalogue-$piece-$format';
      testWidgets(file, (tester) async {
        final container = hubContainer(
          catalog: FakeHubCatalog(const [
            CatalogHit(
              id: 'c1',
              title: 'Lettre à Élise',
              composer: 'Ludwig van Beethoven',
              level: PracticeLevel.intermediate,
              license: 'CC-BY-4.0',
              source: 'mutopia',
              timeSig: '3/8',
              hasPreview: true,
              openingNotes:
                  '1 G2 0 3/8 E5/16 D#5/16 | E5/16 D#5/16 E5/16 B4/16 D5/16 C5/16',
            ),
          ])..saved.add('c1'),
          uploads: FakeHubUploads(
            mine: [
              ContributedScore(
                id: 'u1',
                level: PracticeLevel.beginner,
                createdAt: DateTime.utc(2026, 5),
                measureCount: 4,
                timeSig: '3/4',
                keyFifths: 0,
                title: 'Valse du dimanche',
                favorite: false,
                openingNotes: '1 G2 0 3/4 G4/4 B4/4 D5/4 | C5/4 A4/4 F4/4',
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
        await tester.tap(
          format == 'mobile'
              ? find.byTooltip('Mes partitions')
              : find.text('Mes partitions'),
        );
        await settleHub(tester);
        await tester.tap(find.text(title).first);
        await settleHub(tester);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('shots/$file.png'),
        );
      });
    }
  }
}
