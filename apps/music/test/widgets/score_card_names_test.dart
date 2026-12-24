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
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/services/leaderboard_service.dart';
import 'package:music/state/catalog_names.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/widgets/score_card.dart';

@GenerateNiceMocks([MockSpec<LeaderboardService>()])
import 'score_card_names_test.mocks.dart';

CatalogEntry _entry({
  String title = 'Für Elise',
  Map<String, LocalizedName> names = const {},
}) => CatalogEntry(
  id: 'catalog-x',
  title: title,
  composer: 'Beethoven',
  localizedNames: names,
  level: PracticeLevel.beginner,
  catalogId: 'cid',
);

/// Shows one card in an app whose language the returned notifier drives.
Future<ValueNotifier<Locale>> _pump(
  WidgetTester tester,
  CatalogEntry entry,
  String language,
) async {
  final boards = MockLeaderboardService();
  when(boards.getMyStandings(any)).thenAnswer((_) async => const {});
  final locale = ValueNotifier(Locale(language));
  addTearDown(locale.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [leaderboardServiceProvider.overrideWithValue(boards)],
      child: ValueListenableBuilder(
        valueListenable: locale,
        builder: (_, value, child) => MaterialApp(
          locale: value,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: child,
        ),
        child: Scaffold(
          body: Center(
            child: SizedBox(
              width: 220,
              height: 320,
              child: ScoreCard(entry: entry, onTap: () {}),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return locale;
}

void main() {
  const names = {
    'en': LocalizedName(title: 'For Elise'),
    'fr': LocalizedName(
      title: 'La Lettre à Élise',
      composer: 'Ludwig van Beethoven',
    ),
  };

  testWidgets('shows the French names in French', (tester) async {
    await _pump(tester, _entry(names: names), 'fr');
    expect(find.text('La Lettre à Élise'), findsOneWidget);
    expect(find.text('Ludwig van Beethoven'), findsOneWidget);
  });

  testWidgets('falls back to English, the composer on its own', (tester) async {
    await _pump(tester, _entry(names: names), 'it');
    expect(find.text('For Elise'), findsOneWidget);
    // No Italian nor English composer: the original.
    expect(find.text('Beethoven'), findsOneWidget);
  });

  testWidgets('a language change renames the card already on screen', (
    tester,
  ) async {
    final locale = await _pump(tester, _entry(names: names), 'en');
    expect(find.text('For Elise'), findsOneWidget);
    // The same entry: nothing was loaded again.
    locale.value = const Locale('fr');
    await tester.pumpAndSettle();
    expect(find.text('La Lettre à Élise'), findsOneWidget);
    expect(find.text('For Elise'), findsNothing);
  });

  testWidgets('an untitled score is labelled in the app language', (
    tester,
  ) async {
    await _pump(tester, _entry(title: ''), 'es');
    expect(find.text('Sin título'), findsOneWidget);
  });
}
