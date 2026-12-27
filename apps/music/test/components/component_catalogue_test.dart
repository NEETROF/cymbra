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

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/theme/cymbra_metrics.dart';
import 'package:music/theme/redesign_theme.dart';

import 'component_catalogue.dart';

void main() {
  test('every file of the catalogue is listed, in alphabetical order', () {
    final files = [
      for (final file in Directory('test/components/catalogue').listSync())
        if (file.path.endsWith('.dart'))
          file.uri.pathSegments.last.replaceAll('.dart', ''),
    ]..remove('catalogue_entry');
    expect([for (final entry in componentCatalogue) entry.name], files..sort());
  });

  testWidgets('the whole catalogue can be browsed', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: redesignThemeData(Brightness.light, CymbraMetrics.large),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const ComponentCatalogue(),
        ),
      ),
    );
    await tester.scrollUntilVisible(
      find.text('Switch, from the theme'),
      400,
      scrollable: find.byType(Scrollable).first,
      // Fifty by default: the catalogue only gets longer.
      maxScrolls: 500,
    );
  });
}
