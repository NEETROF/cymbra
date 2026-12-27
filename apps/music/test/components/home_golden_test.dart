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
import 'package:music/screens/home_view.dart';
import 'package:music/theme/cymbra_metrics.dart';
import 'package:music/theme/redesign_theme.dart';

import '../support/sample_home.dart';

/// The home beside the space of the rail, in the three drawn formats and both
/// themes. Refresh on macOS with
/// `flutter test --tags golden --update-goldens test/components`.
void main() {
  const formats = {
    'phone': (Size(820, 440), 62.0, 0.0, TargetPlatform.iOS),
    'tablet': (Size(1176, 1032), 0.0, 32.0, TargetPlatform.iOS),
    'desktop': (Size(1224, 900), 0.0, 0.0, TargetPlatform.macOS),
  };
  for (final brightness in Brightness.values) {
    for (final MapEntry(key: name, value: format) in formats.entries) {
      for (final drums in [false, true]) {
        final instrument = drums ? 'drums' : 'piano';
        testWidgets(
          'home, ${brightness.name}, $name, $instrument',
          tags: 'golden',
          variant: TargetPlatformVariant.only(format.$4),
          (tester) async {
            final (size, right, top, _) = format;
            tester.view
              ..physicalSize = size
              ..devicePixelRatio = 1
              ..padding = FakeViewPadding(right: right, top: top);
            addTearDown(tester.view.reset);
            await tester.pumpWidget(
              MaterialApp(
                debugShowCheckedModeBanner: false,
                locale: const Locale('fr'),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                theme: redesignThemeData(
                  brightness,
                  name == 'phone' ? CymbraMetrics.phone : CymbraMetrics.large,
                ),
                home: Scaffold(body: sampleHome(drums: drums)),
              ),
            );
            await tester.pumpAndSettle();
            await expectLater(
              find.byType(HomeView),
              matchesGoldenFile(
                'goldens/home_${brightness.name}_${name}_$instrument.png',
              ),
            );
          },
        );
      }
    }
  }
}
