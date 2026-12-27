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
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/theme/cymbra_metrics.dart';
import 'package:music/theme/redesign_theme.dart';

import 'component_catalogue.dart';

/// Golden images of every shared component, in both themes and both size sets.
/// Tagged `golden`: refresh on macOS with
/// `flutter test --tags golden --update-goldens test/components`.
void main() {
  const formats = {
    'phone': (Size(956, 2620), CymbraMetrics.phone, TargetPlatform.iOS),
    'large': (Size(1440, 3340), CymbraMetrics.large, TargetPlatform.macOS),
  };
  for (final brightness in Brightness.values) {
    for (final MapEntry(key: name, value: format) in formats.entries) {
      testWidgets(
        'catalogue, ${brightness.name}, $name',
        tags: 'golden',
        variant: TargetPlatformVariant.only(format.$3),
        (tester) async {
          final (size, metrics, _) = format;
          tester.view
            ..physicalSize = size
            ..devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            MaterialApp(
              debugShowCheckedModeBanner: false,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              theme: redesignThemeData(brightness, metrics),
              home: MediaQuery(
                // The catalogue is taller than a phone: tell it the format.
                data: MediaQueryData(
                  size: metrics.compact
                      ? const Size(956, 440)
                      : const Size(1440, 900),
                ),
                child: const ComponentCatalogue(),
              ),
            ),
          );
          await tester.pumpAndSettle();
          await expectLater(
            find.byType(ComponentCatalogue),
            matchesGoldenFile('goldens/catalogue_${brightness.name}_$name.png'),
          );
        },
      );
    }
  }
}
