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

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/components/area_rail.dart';
import 'package:music/theme/cymbra_metrics.dart';
import 'package:music/theme/redesign_theme.dart';

/// Golden images of the rail in the three drawn formats and both themes, for
/// the piano and, without Path, for the drums. Refresh on macOS with
/// `flutter test --tags golden --update-goldens test/components`.
void main() {
  const formats = {
    'phone': (Size(956, 440), 62.0, 0.0, TargetPlatform.iOS),
    'tablet': (Size(1376, 1032), 0.0, 32.0, TargetPlatform.iOS),
    'desktop': (Size(1440, 900), 0.0, 0.0, TargetPlatform.macOS),
  };
  for (final brightness in Brightness.values) {
    for (final MapEntry(key: name, value: format) in formats.entries) {
      for (final drums in [false, true]) {
        final instrument = drums ? 'drums' : 'piano';
        testWidgets(
          'rail, ${brightness.name}, $name, $instrument',
          tags: 'golden',
          variant: TargetPlatformVariant.only(format.$4),
          (tester) async {
            final (size, left, top, _) = format;
            tester.view
              ..physicalSize = size
              ..devicePixelRatio = 1
              ..padding = FakeViewPadding(left: left, top: top);
            addTearDown(tester.view.reset);
            await tester.pumpWidget(
              MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: redesignThemeData(
                  brightness,
                  name == 'phone' ? CymbraMetrics.phone : CymbraMetrics.large,
                ),
                home: Align(
                  alignment: Alignment.centerLeft,
                  // Alone in the picture, at its own width.
                  child: RepaintBoundary(
                    child: _rail(drums: drums, guest: drums),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            await expectLater(
              find.byType(AreaRail),
              matchesGoldenFile(
                'goldens/rail_${brightness.name}_${name}_$instrument.png',
              ),
            );
          },
        );
      }
    }
  }
}

AreaRail _rail({required bool drums, required bool guest}) {
  RailEntry entry(IconData icon, String label, {bool current = false}) =>
      RailEntry(icon: icon, label: label, current: current, onTap: () {});
  return AreaRail(
    entries: [
      entry(Icons.play_arrow, 'Jouer', current: true),
      if (!drums) entry(Icons.menu_book, 'Parcours'),
      entry(Icons.search, 'Catalogue'),
      entry(Icons.groups, 'Communauté'),
      entry(Icons.graphic_eq, 'Sons'),
    ],
    instruments: RailInstruments(
      semanticLabel: 'Instrument',
      entries: [
        entry(Icons.piano, 'Piano', current: !drums),
        entry(Icons.album_outlined, 'Batterie', current: drums),
      ],
    ),
    account: guest
        ? entry(Icons.login, 'Se connecter')
        : entry(Icons.person, 'Mon profil'),
    settings: guest ? entry(Icons.settings, 'Réglages') : null,
  );
}
