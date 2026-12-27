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

@Tags(['golden'])
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:music/screens/player_screen.dart';
import 'package:music/services/catalog_service.dart';
import 'package:music/services/connectivity_service.dart';
import 'package:music/state/best_score.dart';
import 'package:music/state/player_data.dart';
import 'package:music/state/score_catalog.dart';

import '../state/music_data_erasure_test.mocks.dart'
    show MockConnectivityService;
import '../support/notation_fakes.dart';
import '../support/opening_document.dart';
import '../support/player_harness.dart';
import '../widgets/player_early_exit_test.mocks.dart';

const _piece = CatalogEntry(
  id: 'sample',
  title: 'Arabesque n° 1',
  composer: 'Claude Debussy',
  assetPath: 'assets/scores/beginner/sample.musicxml',
  level: PracticeLevel.beginner,
  catalogId: 'published',
);

/// Views of a piece that waits, with the port of its instrument.
final _views = {
  // Every state in both themes; one of each is enough for the others, which
  // say the same thing.
  'staff': (openingDocument, RenderMode.staff, 'Piano', true),
  'cascade': (openingDocument, RenderMode.synthesia, 'Piano', false),
  'staff_drums': (sampleOpenGrooveDocument, RenderMode.staff, 'TD-17', false),
  'page': (
    () => sampleManyMeasureDocument(bars: 32),
    RenderMode.partition,
    'Piano',
    false,
  ),
  'page_drums': (
    sampleOpenGrooveDocument,
    RenderMode.partition,
    'TD-17',
    false,
  ),
};

/// The screens of `Refonte-ouverture-*`, `Refonte-ouverture-portee-*`, `Refonte-ouverture-partition-*`
/// and of the same views for the drums, beside their drawings.
void main() {
  const formats = {
    'phone': (
      Size(956, 440),
      TargetPlatform.iOS,
      FakeViewPadding(left: 62, right: 62, bottom: 21),
    ),
    'tablet': (
      Size(1376, 1032),
      TargetPlatform.iOS,
      FakeViewPadding(top: 32, bottom: 20),
    ),
    'desktop': (Size(1440, 900), TargetPlatform.macOS, FakeViewPadding.zero),
  };

  for (final MapEntry(key: view, value: (document, mode, port, everyState))
      in _views.entries) {
    for (final MapEntry(key: format, value: (size, platform, padding))
        in formats.entries) {
      // A phone has no page.
      if (format == 'phone' && mode == RenderMode.partition) continue;
      for (final brightness in Brightness.values) {
        for (final plugged in [true, false]) {
          if (!everyState && plugged != (brightness == Brightness.dark)) {
            continue;
          }
          final state = plugged ? 'ready' : 'unplugged';
          final name = '${view}_${state}_${brightness.name}_$format';
          testWidgets(name, (t) async {
            debugDefaultTargetPlatformOverride = platform;
            // The bar at the bottom of the screen has a soft one.
            debugDisableShadows = false;
            t.platformDispatcher.platformBrightnessTestValue = brightness;
            addTearDown(t.platformDispatcher.clearAllTestValues);
            t.view.padding = padding;
            t.view.viewPadding = padding;
            final catalog = MockCatalogService();
            when(
              catalog.fetchScoreBytes(
                any,
                ifNoneMatch: anyNamed('ifNoneMatch'),
              ),
            ).thenAnswer(
              (_) async => ScoreBytesResult(
                data: Uint8List(1),
                etag: 'e',
                unchanged: false,
              ),
            );
            final h = PlayerHarness(t);
            await h.open(
              size: size,
              port: plugged ? port : null,
              locale: const Locale('fr'),
              document: document(),
              piece: _piece,
              overrides: [
                catalogServiceProvider.overrideWithValue(catalog),
                connectivityServiceProvider.overrideWithValue(
                  MockConnectivityService(),
                ),
                bestScoreProvider('published').overrideWith((_) async => 45),
              ],
            );
            h.player.setMode(mode);
            await h.settle(20);
            await expectLater(
              find.byType(PlayerScreen),
              matchesGoldenFile('goldens/player_opening_$name.png'),
            );
            await h.close();
            debugDefaultTargetPlatformOverride = null;
            debugDisableShadows = true;
          });
        }
      }
    }
  }
}
