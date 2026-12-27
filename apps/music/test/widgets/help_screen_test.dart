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
import 'package:music/components/discord_invitation.dart';
import 'package:music/components/question_tile.dart';
import 'package:music/screens/help_screen.dart';
import 'package:music/screens/library_screen.dart';
import 'package:music/screens/notation_glossary_screen.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/state/coaching_notifier.dart';
import 'package:music/state/community_invite.dart';
import 'package:music/state/help_questions.dart';
import 'package:music/state/instrument_context.dart';
import 'package:music/state/score_catalog.dart';

import '../support/auth_fakes.dart';
import '../support/auth_harness.dart';
import '../support/localized.dart';
import '../support/prefs_fakes.dart';

const _entry = CatalogEntry(
  id: 'sample',
  title: 'Sample Piece',
  composer: 'Tester',
  assetPath: 'assets/scores/beginner/sample.musicxml',
  level: PracticeLevel.beginner,
);

Future<ProviderContainer> _pumpHelp(
  WidgetTester tester, {
  Size size = const Size(1176, 1032),
  AppInstrument instrument = AppInstrument.keyboard,
  Locale locale = const Locale('fr'),
  double textScale = 1,
  bool invited = true,
  List<Override> overrides = const [],
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  final container = ProviderContainer(
    overrides: [
      preferencesServiceProvider.overrideWithValue(FakePreferencesService()),
      effectiveInstrumentContextProvider.overrideWithValue(instrument),
      communityInviteEnabledProvider.overrideWithValue(invited),
      ...overrides,
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: localizedApp(const HelpScreen(), locale: locale),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

void main() {
  testWidgets('the questions are listed, the first one open', (tester) async {
    await _pumpHelp(tester);
    for (final question in const [
      'Comment est calculé mon score ?',
      'À quoi sert « M’attendre » ?',
      'Que faire avec mes points ?',
      'Comment marchent les classements ?',
      'Qui peut voir mon profil ?',
      'Mon clavier n’est pas reconnu',
      'Où sont gardés mes scores ?',
    ]) {
      expect(find.text(question), findsOneWidget, reason: question);
    }
    expect(find.textContaining('La moitié vient du rythme'), findsOneWidget);
  });

  testWidgets('nothing speaks of a part that is not delivered', (tester) async {
    await _pumpHelp(tester);
    expect(find.textContaining('trois morceaux'), findsNothing);
    await tester.tap(find.text('Où sont gardés mes scores ?'));
    await tester.pumpAndSettle();
    expect(find.textContaining('tous tes appareils'), findsNothing);
  });

  testWidgets('one question is open at a time, and closes again', (
    tester,
  ) async {
    await _pumpHelp(tester);
    await tester.tap(find.text('Que faire avec mes points ?'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Débloquer des sons'), findsOneWidget);
    expect(find.textContaining('La moitié vient du rythme'), findsNothing);

    await tester.tap(find.text('Que faire avec mes points ?'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Débloquer des sons'), findsNothing);
  });

  testWidgets('the drums have their own answers', (tester) async {
    await _pumpHelp(tester, instrument: AppInstrument.drums);
    expect(find.text('Lire la batterie'), findsOneWidget);
    expect(find.text('Ma batterie n’est pas reconnue'), findsOneWidget);
    expect(find.textContaining('frappes justes'), findsOneWidget);
  });

  testWidgets('a search keeps the matching questions, or says there is none', (
    tester,
  ) async {
    await _pumpHelp(tester);
    await tester.enterText(find.byType(TextField), 'score');
    await tester.pumpAndSettle();
    expect(find.byType(QuestionTile), findsNWidgets(3));
    expect(find.textContaining('La moitié vient du rythme'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.byType(QuestionTile), findsNothing);
    await tester.tap(find.text('Effacer la recherche'));
    await tester.pumpAndSettle();
    expect(find.byType(QuestionTile), findsNWidgets(7));
  });

  testWidgets('the signs open from the help', (tester) async {
    await _pumpHelp(tester);
    await tester.tap(find.text('Voir les signes'));
    await tester.pumpAndSettle();
    expect(find.byType(NotationGlossaryScreen), findsOneWidget);
    await tester.tap(find.byKey(const Key('page-back')));
    await tester.pumpAndSettle();
    expect(find.byType(NotationGlossaryScreen), findsNothing);
  });

  testWidgets('it fits every format and language, with a larger text', (
    tester,
  ) async {
    for (final locale in const ['fr', 'en', 'es', 'it']) {
      for (final size in const [
        Size(1176, 1032),
        Size(758, 440),
        Size(700, 620),
      ]) {
        final container = await _pumpHelp(
          tester,
          size: size,
          locale: Locale(locale),
          textScale: 1.3,
        );
        for (final question in HelpQuestion.values) {
          container
              .read(helpQuestionsProvider.notifier)
              .toggle(question, shown: false);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '$locale $size');
        }
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      }
    }
  });

  testWidgets('the questions end with the way to ask on Discord', (
    tester,
  ) async {
    var opened = 0;
    await _pumpHelp(
      tester,
      overrides: [openCommunityProvider.overrideWithValue(() => opened++)],
    );
    final invitation = find.byType(DiscordInvitation);
    final panel = find.ancestor(of: invitation, matching: find.byType(Card));
    expect(tester.getRect(invitation).bottom, tester.getRect(panel).bottom);
    await tester.tap(find.text('Demander sur Discord'));
    expect(opened, 1);

    // It stays whatever the search finds.
    await tester.enterText(find.byType(TextField), 'score');
    await tester.pumpAndSettle();
    expect(find.text('Demander sur Discord'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('Demander sur Discord'), findsOneWidget);
  });

  testWidgets('without the invitation, the questions fill their panel', (
    tester,
  ) async {
    await _pumpHelp(tester, invited: false);
    expect(find.text('Demander sur Discord'), findsNothing);
    expect(find.byType(QuestionTile), findsNWidgets(7));
  });

  testWidgets('the guided player sequence can be replayed from help', (
    tester,
  ) async {
    final container = await _pumpHelp(tester);
    expect(container.read(coachingProvider).replayArmed, isFalse);

    await tester.tap(find.byKey(const Key('help-replay-player-tour')));
    await tester.pumpAndSettle();

    // Armed: the sequence runs the next time a score is opened, and the button
    // says so rather than pretending it started here.
    expect(container.read(coachingProvider).replayArmed, isTrue);
    expect(
      find.text('La visite se lancera au prochain morceau que tu ouvres.'),
      findsWidgets,
    );
  });

  testWidgets('help never surfaces moderation to a player', (tester) async {
    await _pumpHelp(tester);
    for (final word in const [
      'Moderation',
      'moderation',
      'Reject',
      'Pending',
      'modération',
      'refus',
    ]) {
      expect(find.textContaining(word), findsNothing, reason: word);
    }
  });

  testWidgets('help is reachable from the library, signed out too', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = ProviderContainer(
      overrides: [
        ...authOverrides(store: FakeTokenStore(guest: true)),
        scoreCatalogProvider.overrideWithValue(const [_entry]),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: localizedApp(const LibraryScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('library-help')));
    await tester.pumpAndSettle();
    expect(find.byType(HelpScreen), findsOneWidget);
  });
}
