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
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/theme/cymbra_metrics.dart';
import 'package:music/theme/redesign_theme.dart';

import 'catalogue/catalogue_entry.dart';
import 'component_catalogue.dart';

/// Golden images of each shared component, in both themes and both size sets,
/// in `catalogue/goldens/`. A new component changes nothing in this file.
void main() {
  // The size is that of the window: an image is as tall as its samples.
  const formats = {
    'phone': (Size(956, 440), CymbraMetrics.phone, TargetPlatform.iOS),
    'large': (Size(1440, 900), CymbraMetrics.large, TargetPlatform.macOS),
  };
  for (final entry in componentCatalogue) {
    for (final brightness in Brightness.values) {
      for (final MapEntry(key: format, value: (size, metrics, platform))
          in formats.entries) {
        testWidgets(
          'catalogue, ${entry.name}, ${brightness.name}, $format',
          tags: 'golden',
          variant: TargetPlatformVariant.only(platform),
          (tester) async {
            tester.view
              ..physicalSize = size
              ..devicePixelRatio = 1;
            addTearDown(tester.view.reset);
            await tester.pumpWidget(
              ProviderScope(
                child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: redesignThemeData(brightness, metrics),
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                  locale: const Locale('fr'),
                  home: SingleChildScrollView(
                    child: RepaintBoundary(child: CatalogueSheet(entry)),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            await expectLater(
              find.byType(CatalogueSheet),
              matchesGoldenFile(
                'catalogue/goldens/${entry.name}_${brightness.name}_$format.png',
              ),
            );
          },
        );
      }
    }
  }
}
