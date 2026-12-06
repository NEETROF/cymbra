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
import 'package:music/screens/library_screen.dart';
import 'package:music/theme/cymbra_theme.dart';

Widget _library() => ProviderScope(
  child: MaterialApp(
    theme: buildCymbraTheme(),
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: const [Locale('en')],
    home: const LibraryScreen(),
  ),
);

void main() {
  // A window tall enough for the three shelves: the page builds them as they
  // come into view.
  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_library());
    await tester.pumpAndSettle();
  }

  testWidgets('the library shelves the piano scores by level', (tester) async {
    await open(tester);

    expect(find.text('Cymbra — Score Library'), findsOneWidget);
    for (final level in ['Beginner', 'Intermediate', 'Advanced']) {
      expect(find.text(level), findsOneWidget);
    }
    for (final title in [
      'Ode to Joy (theme)',
      'Twinkle, Twinkle, Little Star',
      'Minuet in G (BWV Anh. 114)',
      'Arabesque, L. 66 No. 1 in E Major',
      'Prelude in E minor, Op. 28 No. 4',
    ]) {
      expect(find.text(title), findsOneWidget);
    }
    expect(find.text('Rock basique'), findsNothing);
  });

  testWidgets('the switch shows the drum scores instead', (tester) async {
    await open(tester);

    await tester.tap(find.text('Drums'));
    await tester.pumpAndSettle();

    for (final title in [
      'Premiers pas',
      'Rock basique',
      'Groove ouvert',
      'Autour des fûts',
    ]) {
      expect(find.text(title), findsOneWidget);
    }
    expect(find.text('Ode to Joy (theme)'), findsNothing);
  });

  testWidgets('a drum score says it is not played here', (tester) async {
    await open(tester);
    await tester.tap(find.text('Drums'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Rock basique'));
    await tester.pump();

    expect(
      find.text('Piano scores only — Rock basique cannot be played here.'),
      findsOneWidget,
    );
    expect(find.byType(LibraryScreen), findsOneWidget);
  });

  testWidgets('the bar leads nowhere else', (tester) async {
    await open(tester);

    // The app's bar has the catalogue, the rating deck, the community, the
    // help and the account; the prototype's has none, nor has this one.
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.byType(IconButton),
      ),
      findsNothing,
    );
  });
}
