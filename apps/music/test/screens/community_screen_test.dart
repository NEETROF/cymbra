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
import 'package:music/components/ranking.dart';
import 'package:music/components/state_panels.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/screens/community_screen.dart';
import 'package:music/screens/onboarding/sign_in_invitation.dart';
import 'package:music/state/app_area.dart';
import 'package:music/state/global_leaderboard.dart';
import 'package:music/state/instrument_context.dart';
import 'package:music/state/leaderboard.dart';
import 'package:music/theme/cymbra_tokens.dart';

import '../support/community_samples.dart';
import '../support/global_leaderboard_fakes.dart';

Future<void> _show(
  WidgetTester tester,
  ProviderContainer container, {
  DrawnFormat format = DrawnFormat.tablet,
  Widget screen = const CommunityScreen(),
  Locale locale = const Locale('en'),
}) async {
  format.applyTo(tester);
  await tester.pumpWidget(inContainer(container, screen, locale: locale));
  await tester.pumpAndSettle();
}

Finder _inPodium(String text) =>
    find.descendant(of: find.byType(Podium), matching: find.text(text));

Finder _inRow(String text) =>
    find.descendant(of: find.byType(RankRow), matching: find.text(text));

void main() {
  const large = TargetPlatformVariant({
    TargetPlatform.iOS,
    TargetPlatform.macOS,
  });

  testWidgets('three on the podium, the others listed from the fourth', (
    tester,
  ) async {
    final service = serviceWith(drawnSeason);
    await _show(tester, communityContainer(service));

    for (final name in ['Mirabelle', 'Noam', 'Inès']) {
      expect(_inPodium(name), findsOneWidget);
      expect(_inRow(name), findsNothing);
    }
    expect(_inPodium('24.6 pts'), findsOneWidget);
    expect(_inRow('4'), findsOneWidget);
    expect(_inRow('Tom'), findsOneWidget);
    expect(_inRow('19 pieces'), findsOneWidget);
    expect(_inRow('21.8 pts'), findsOneWidget);
    expect(_inRow('Anonymous'), findsOneWidget);
    // The default read is the CURRENT season (empty season id on the wire).
    expect(service.requests, [(LeaderboardMode.tempo, '')]);
  }, variant: large);

  testWidgets('a phone leaves the unit out of the list and has the short '
      'invitation', (tester) async {
    await _show(
      tester,
      communityContainer(serviceWith(drawnSeason)),
      format: DrawnFormat.phone,
    );
    expect(_inRow('21.8'), findsOneWidget);
    expect(find.text('Discord'), findsOneWidget);
    expect(find.text('34th of 212'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('with three players or fewer, the list shows them too', (
    tester,
  ) async {
    final board = sampleBoard(const [('Ada', 9, 1), ('Bob', 8, 1)], total: 2);
    await _show(tester, communityContainer(serviceWith(board)));
    expect(_inPodium('Ada'), findsOneWidget);
    expect(_inRow('Ada'), findsOneWidget);
    expect(_inRow('Bob'), findsOneWidget);
    // The reader has not played yet.
    expect(find.text('No place yet'), findsOneWidget);
  });

  testWidgets('the toggle shows the other ranking', (tester) async {
    final service = FakeGlobalLeaderboardService(
      boards: {
        FakeGlobalLeaderboardService.key(LeaderboardMode.tempo, ''):
            sampleBoard(const [('tempoking', 9, 1)]),
        FakeGlobalLeaderboardService.key(LeaderboardMode.reaction, ''):
            sampleBoard(const [('reactionqueen', 9, 1)]),
      },
    );
    await _show(tester, communityContainer(service));
    expect(_inPodium('tempoking'), findsOneWidget);

    await tester.tap(find.text('Wait for me'));
    await tester.pumpAndSettle();
    expect(_inPodium('reactionqueen'), findsOneWidget);
    expect(find.text('tempoking'), findsNothing);
    expect(service.requests.last, (LeaderboardMode.reaction, ''));
  });

  group('seasons', () {
    const past = '2026-11-02';
    FakeGlobalLeaderboardService service({GlobalLeaderboard? pastBoard}) =>
        FakeGlobalLeaderboardService(
          seasons: drawnSeasons,
          boards: {
            FakeGlobalLeaderboardService.key(LeaderboardMode.tempo, ''):
                drawnSeason,
            FakeGlobalLeaderboardService.key(LeaderboardMode.tempo, past):
                ?pastBoard,
          },
        );

    // The name of a season follows the time zone of the machine.
    String nameOf(String id) {
      final day = seasonStart(id)!;
      const months = {8: 'Aug', 9: 'Sep', 10: 'Oct', 11: 'Nov', 12: 'Dec'};
      return '${months[day.month]} ${day.day}';
    }

    Future<void> openPast(WidgetTester tester) async {
      await tester.tap(find.byKey(const Key('community-season')));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining(nameOf(past)).last);
      await tester.pumpAndSettle();
    }

    testWidgets('the menu lists the live one, its days left, then the others', (
      tester,
    ) async {
      await _show(tester, communityContainer(service()));
      await tester.tap(find.byKey(const Key('community-season')));
      await tester.pumpAndSettle();
      expect(find.text('9 days left'), findsOneWidget);
      for (final id in drawnSeasons.pastSeasonIds) {
        expect(find.textContaining(nameOf(id)), findsOneWidget);
      }
    });

    testWidgets('a past one shows where the player finished', (tester) async {
      final fake = service(
        pastBoard: sampleBoard(
          const [('lastchamp', 27, 9)],
          own: (28, 12.6),
          total: 240,
        ),
      );
      await _show(tester, communityContainer(fake));
      await openPast(tester);
      expect(_inPodium('lastchamp'), findsOneWidget);
      expect(find.text('You finished'), findsOneWidget);
      expect(find.text('28th of 240'), findsOneWidget);
      expect(
        find.text('This season is over. Its ranking no longer changes.'),
        findsOneWidget,
      );
      expect(fake.requests.last, (LeaderboardMode.tempo, past));
    });

    testWidgets('a past one the player skipped says so', (tester) async {
      await _show(
        tester,
        communityContainer(
          service(pastBoard: sampleBoard(const [('lastchamp', 27, 9)])),
        ),
      );
      await openPast(tester);
      expect(find.text("You didn't play this season"), findsOneWidget);
    });

    testWidgets('a past one nobody played offers nothing to play', (
      tester,
    ) async {
      await _show(tester, communityContainer(service()));
      await openPast(tester);
      expect(find.byType(EmptyState), findsOneWidget);
      expect(find.byKey(const Key('community-choose-piece')), findsNothing);
    });

    testWidgets('without a list of seasons, the live one stays', (
      tester,
    ) async {
      await _show(
        tester,
        communityContainer(
          serviceWith(drawnSeason, seasons: GlobalSeasons.empty),
        ),
      );
      expect(find.text('Current season'), findsOneWidget);
      expect(_inPodium('Mirabelle'), findsOneWidget);
    });

    testWidgets('changing the instrument keeps the mode and the season', (
      tester,
    ) async {
      final instrument = StateProvider((_) => AppInstrument.keyboard);
      final fake = service(
        pastBoard: sampleBoard(const [('lastchamp', 27, 9)]),
      );
      final container = communityContainer(
        fake,
        overrides: [
          effectiveInstrumentContextProvider.overrideWith(
            (ref) => ref.watch(instrument),
          ),
        ],
      );
      await _show(tester, container);
      await tester.tap(find.text('Wait for me'));
      await openPast(tester);
      container.read(instrument.notifier).state = AppInstrument.drums;
      await tester.pumpAndSettle();
      expect(fake.requests.last, (LeaderboardMode.reaction, past));
      expect(fake.instruments.last, AppInstrument.drums);
    });
  });

  testWidgets('a private player sees their place without being listed', (
    tester,
  ) async {
    await _show(tester, communityContainer(serviceWith(drawnSeason)));
    expect(find.byKey(const Key('community-own-standing')), findsOneWidget);
    expect(find.text('Your place'), findsOneWidget);
    expect(find.text('34th of 212'), findsOneWidget);
    expect(find.text('9.4 pts'), findsOneWidget);
    expect(find.textContaining('(you)'), findsNothing);
  });

  testWidgets('the only player being private still sees their place', (
    tester,
  ) async {
    final board = sampleBoard(const [], own: (1, 9.4), total: 0);
    await _show(tester, communityContainer(serviceWith(board)));
    expect(find.byKey(const Key('community-own-standing')), findsOneWidget);
    expect(find.byType(RankRow), findsNothing);
  });

  testWidgets('a listed player finds their own row marked', (tester) async {
    final board = GlobalLeaderboard(
      seasonId: '',
      entries: [
        for (var rank = 1; rank <= 4; rank++)
          globalEntry(rank: rank, userId: rank == 4 ? 'me' : 'p$rank'),
      ],
      total: 4,
      own: globalEntry(rank: 4, userId: 'me'),
    );
    await _show(tester, communityContainer(serviceWith(board)));
    expect(find.text('@me (you)'), findsOneWidget);
    expect(tester.widget<RankRow>(find.byType(RankRow)).isPlayer, isTrue);
    expect(tester.widget<RankRow>(find.byType(RankRow)).onTap, isNull);
  });

  for (final format in DrawnFormat.values) {
    testWidgets('the row of the player keeps clear of the edges of the card: '
        '${format.name}', (tester) async {
      final board = GlobalLeaderboard(
        seasonId: '',
        entries: [
          for (var rank = 1; rank <= 5; rank++)
            globalEntry(rank: rank, userId: rank == 4 ? 'me' : 'p$rank'),
        ],
        total: 5,
        own: globalEntry(rank: 4, userId: 'me'),
      );
      await _show(
        tester,
        communityContainer(serviceWith(board)),
        format: format,
      );
      Rect surface(int row) => tester.getRect(
        find.descendant(
          of: find.byType(RankRow).at(row),
          matching: find.byType(Material),
        ),
      );
      final card = tester.getRect(
        find.ancestor(
          of: find.byType(RankRow).first,
          matching: find.byType(Card),
        ),
      );
      expect(surface(0).left, greaterThan(card.left + 5));
      expect(surface(0).right, lessThan(card.right - 5));
      expect(surface(0).top, greaterThan(card.top + 5));
      // Same height as the others, and its words in line with theirs.
      expect(
        tester.getSize(find.byType(RankRow).at(0)),
        tester.getSize(find.byType(RankRow).at(1)),
      );
      expect(
        tester.getTopLeft(_inRow('4')).dx,
        tester.getTopLeft(_inRow('5')).dx,
      );
    });
  }

  group('an empty season', () {
    testWidgets('leads to the catalogue', (tester) async {
      final container = communityContainer(serviceWith(null));
      final area = container.listen(currentAreaProvider, (_, _) {});
      await _show(tester, container);
      expect(find.text('The season begins'), findsOneWidget);
      expect(find.byType(DiscordInvitation), findsOneWidget);
      await tester.tap(find.byKey(const Key('community-choose-piece')));
      await tester.pumpAndSettle();
      expect(area.read(), AppArea.catalogue);
    });

    testWidgets('speaks of the drums to a drummer', (tester) async {
      await _show(
        tester,
        communityContainer(serviceWith(null), instrument: AppInstrument.drums),
      );
      expect(find.textContaining('drum'), findsOneWidget);
    });
  });

  testWidgets('a failed read says so and can be tried again', (tester) async {
    final service = FakeGlobalLeaderboardService(fail: true);
    await _show(tester, communityContainer(service));
    expect(find.text("Couldn't load the leaderboard."), findsOneWidget);
    expect(find.textContaining('Exception'), findsNothing);
    final before = service.requests.length;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(service.requests.length, greaterThan(before));
  });

  group('a guest', () {
    testWidgets('is invited to sign in, and nothing is asked of the server', (
      tester,
    ) async {
      final service = serviceWith(drawnSeason);
      await _show(tester, communityContainer(service, signedIn: false));
      expect(find.text('Sign in to see the rankings'), findsOneWidget);
      expect(find.byKey(const Key('community-mode')), findsNothing);
      expect(find.byKey(const Key('community-season')), findsNothing);
      expect(service.requests, isEmpty);

      await tester.tap(find.byKey(const Key('community-sign-in')));
      await tester.pumpAndSettle();
      expect(find.byType(SignInInvitationScreen), findsOneWidget);
    });

    testWidgets('can still join the community', (tester) async {
      final launcher = RecordingLinkLauncher();
      await _show(
        tester,
        communityContainer(
          serviceWith(null),
          signedIn: false,
          launcher: launcher,
        ),
      );
      await tester.tap(find.text('Join the Discord'));
      expect(launcher.opened, [Uri.parse('https://cymbra.app/discord')]);
    });
  });

  for (final format in [DrawnFormat.phone, DrawnFormat.tablet]) {
    testWidgets(
      'withdrawn, the invitation leaves no gap: ${format.name}',
      (tester) async {
        double top() => tester.getTopLeft(find.byType(Podium)).dy;
        double height() => tester.getSize(find.byType(Podium)).height;
        await _show(
          tester,
          communityContainer(serviceWith(drawnSeason)),
          format: format,
        );
        final (topBefore, heightBefore) = (top(), height());
        await tester.pumpWidget(const SizedBox());
        await _show(
          tester,
          communityContainer(serviceWith(drawnSeason), invite: false),
          format: format,
        );
        expect(find.byType(DiscordInvitation), findsNothing);
        expect(height(), greaterThan(heightBefore));
        if (format == DrawnFormat.tablet) expect(top(), lessThan(topBefore));
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  }

  // Every state, in every format and theme, with the text enlarged, and in the
  // four languages.
  final states = <String, ProviderContainer Function(Brightness)>{
    'season': (b) =>
        communityContainer(serviceWith(drawnSeason), brightness: b),
    'empty': (b) => communityContainer(serviceWith(null), brightness: b),
    'guest': (b) =>
        communityContainer(serviceWith(null), signedIn: false, brightness: b),
    'error': (b) => communityContainer(
      FakeGlobalLeaderboardService(fail: true),
      brightness: b,
    ),
  };
  for (final format in DrawnFormat.values) {
    for (final MapEntry(key: name, value: containerOf) in states.entries) {
      testWidgets(
        'nothing overflows: ${format.name}, $name',
        (tester) async {
          tester.platformDispatcher.textScaleFactorTestValue = 1.3;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          for (final brightness in Brightness.values) {
            for (final locale in AppLocalizations.supportedLocales) {
              await _show(
                tester,
                containerOf(brightness),
                format: format,
                locale: locale,
              );
              expect(tester.takeException(), isNull, reason: '$locale');
              expect(
                tester.element(find.byType(DiscordInvitation)).tokens,
                brightness == Brightness.dark
                    ? CymbraTokens.dark
                    : CymbraTokens.light,
              );
              await tester.pumpWidget(const SizedBox());
            }
          }
        },
        variant: TargetPlatformVariant.only(format.platform),
      );
    }
  }
}
