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
import 'package:music/notation/music_signs.dart';
import 'package:music/screens/badges_screen.dart';
import 'package:music/screens/help_screen.dart';
import 'package:music/screens/notation_glossary_screen.dart';
import 'package:music/screens/profile_screen.dart';
import 'package:music/services/score_upload_service.dart';
import 'package:music/state/app_theme_choice.dart';
import 'package:music/state/community_invite.dart';
import 'package:music/state/instrument_context.dart';
import 'package:music/state/now_provider.dart';
import 'package:music/state/recent_pieces.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/state/score_upload_notifier.dart';
import 'package:music/state/sign_list.dart';
import 'package:music/theme/redesign_theme.dart';
import 'package:music/widgets/mistake_replay.dart';

import 'drawn_catalogue.dart';
import 'hub_harness.dart';
import 'import_harness.dart';
import 'localized.dart';
import 'played_samples.dart';
import 'prefs_fakes.dart';
import 'profile_fixture.dart';
import 'profile_scope.dart';
import 'run_fixtures.dart';

const uprightWindow = Size(744, 1133);

/// Draws a screen; its texts come in the language asked for.
typedef DrawUpright =
    Future<void> Function(
      WidgetTester tester,
      AppThemeChoice theme,
      Locale locale,
    );

typedef _Go = Future<void> Function(WidgetTester tester, AppLocalizations l10n);

Finder _key(String key) => find.byKey(Key(key));

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await settleHub(tester);
}

DrawUpright _catalogue({
  bool drums = false,
  List<Override> overrides = const [],
  _Go? go,
}) => (tester, theme, locale) async {
  final container = hubContainer(
    catalog: FakeHubCatalog(
      drums ? drawnBeats : drawnPieces,
      total: go == null ? 1248 : null,
    ),
    uploads: FakeHubUploads(
      mine: drawnOwn(),
      collections: [
        for (final (i, name) in const ['Concert de juin', 'Pour Léa'].indexed)
          ScoreCollection(id: 'c$i', name: name, createdAt: DateTime.utc(2026)),
      ],
    ),
    instrument: drums ? AppInstrument.drums : AppInstrument.keyboard,
    preferences: FakePreferencesService({'app_theme': theme.name}),
    overrides: overrides,
  );
  await pumpHub(tester, container, size: uprightWindow, locale: locale);
  await go?.call(tester, lookupAppLocalizations(locale));
};

/// A page of the profile or of the help, with the player of the drawings.
DrawUpright _page(Widget page, {_Go? go}) => (tester, theme, locale) async {
  final container = ProviderContainer(
    overrides: [
      ...profileOverrides(theme: theme, activity: drawnActivity()),
      effectiveInstrumentContextProvider.overrideWithValue(
        AppInstrument.keyboard,
      ),
      communityInviteEnabledProvider.overrideWithValue(true),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: localizedApp(page, locale: locale),
    ),
  );
  await tester.pumpAndSettle();
  await go?.call(tester, lookupAppLocalizations(locale));
};

final _now = DateTime(2026, 12, 15, 12);

List<Override> _played(String tries) => [
  recentPiecesProvider.overrideWith(
    () => SampleRecentPieces([
      playedSample(
        drawnPieces.first.title!,
        _now,
        const [],
        mixed: mixedTries(_now, tries),
      ),
    ]),
  ),
  nowFnProvider.overrideWithValue(() => playedNow),
];

/// The screens by the end of the name of their picture, and whether the menu
/// stands beside them.
final uprightScenes = <String, ({bool menu, DrawUpright draw})>{
  'catalogue': (menu: true, draw: _catalogue()),
  'catalogue-filtres': (
    menu: true,
    draw: _catalogue(
      go: (tester, l10n) async {
        await _tap(tester, _key('hub-filters'));
        await _tap(
          tester,
          find.text(PracticeLevel.intermediate.localizedLabel(l10n)).last,
        );
      },
    ),
  ),
  'catalogue-score': (
    menu: true,
    draw: _catalogue(overrides: _played('D41 D47 G20 66')),
  ),
  'catalogue-mes': (
    menu: true,
    draw: _catalogue(
      go: (tester, l10n) => _tap(tester, find.text(l10n.scoreHubMyScores)),
    ),
  ),
  'catalogue-sans-compte': (
    menu: true,
    draw: (tester, theme, locale) => pumpHub(
      tester,
      hubContainer(
        signedIn: false,
        instrument: AppInstrument.keyboard,
        preferences: FakePreferencesService({'app_theme': theme.name}),
      ),
      size: uprightWindow,
      locale: locale,
    ),
  ),
  'batterie-catalogue': (menu: true, draw: _catalogue(drums: true)),
  'importer': (
    menu: false,
    draw: (tester, theme, locale) async {
      final import = ImportHarness(theme: theme);
      await import.open(tester, locale: locale);
      await tester.tap(find.byType(FilledButton));
      await ImportHarness.settle(tester);
      import.container.read(scoreUploadNotifierProvider.notifier)
        ..setLevel(PracticeLevel.beginner)
        ..setRightsBasis(RightsBasis.privateUse)
        ..setRightsAck(true);
      await ImportHarness.settle(tester);
    },
  ),
  'revoir': (
    menu: false,
    draw: (tester, theme, locale) async {
      final review = pianoRunWith(wrongPitch: 76);
      await tester.pumpWidget(
        ProviderScope(
          child: localizedApp(
            RedesignTheme(
              child: MistakeReviewPage(review: review, passage: review.passage),
            ),
            locale: locale,
          ),
        ),
      );
      await settleHub(tester);
      // The mistake of the drawing.
      final next = find.byTooltip(lookupAppLocalizations(locale).reviewNext);
      for (var i = 1; i < 7; i++) {
        await _tap(tester, next);
      }
    },
  ),
  'lire': (
    menu: true,
    draw: _page(
      const NotationGlossaryScreen(),
      go: (tester, l10n) async {
        ProviderScope.containerOf(
          tester.element(find.byType(NotationGlossaryScreen)),
        ).read(signListProvider.notifier).select(MusicSign.sharp);
        await tester.pumpAndSettle();
      },
    ),
  ),
  'aide': (menu: true, draw: _page(const HelpScreen())),
  'profil': (menu: true, draw: _page(const ProfileScreen())),
  'badges': (menu: true, draw: _page(const BadgesScreen())),
};
