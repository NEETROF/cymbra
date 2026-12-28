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
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/components/chips.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/state/community_invite.dart';
import 'package:music/theme/cymbra_metrics.dart';
import 'package:music/theme/redesign_theme.dart';

import '../support/sample_home.dart';

void main() {
  Future<List<String>> pump(
    WidgetTester tester, {
    required Size size,
    bool drums = false,
    bool community = true,
    String language = 'en',
    double textScale = 1,
    int? first,
    bool connected = true,
    bool guest = false,
    bool offline = false,
  }) async {
    final actions = <String>[];
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          communityInviteEnabledProvider.overrideWithValue(community),
          openCommunityProvider.overrideWithValue(() => actions.add('discord')),
        ],
        child: MaterialApp(
          locale: Locale(language),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: redesignThemeData(
            Brightness.dark,
            size.shortestSide < 600 ? CymbraMetrics.phone : CymbraMetrics.large,
          ),
          home: Scaffold(
            body: first != null
                ? sampleFirstPieces(
                    drums: drums,
                    played: first,
                    connected: connected,
                    guest: guest,
                    offline: offline,
                    onAction: actions.add,
                  )
                : sampleHome(
                    drums: drums,
                    connected: connected,
                    offline: offline,
                    onAction: actions.add,
                  ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return actions;
  }

  const phone = Size(820, 440);
  const desktop = Size(1224, 900);

  testWidgets('every piece and card of the phone leads somewhere', (
    tester,
  ) async {
    final actions = await pump(tester, size: phone);
    await tester.tap(find.text('Resume'));
    await tester.tap(find.text('Play').first);
    await tester.tap(find.byTooltip('Replay Ode à la joie'));
    await tester.tap(find.text('Continue'));
    await tester.tap(find.text('Discord'));
    await tester.tap(find.byIcon(Icons.local_fire_department));
    await tester.tap(find.byIcon(Icons.person));
    await tester.tap(find.byIcon(Icons.settings));
    expect(actions, [
      'Arabesque n° 1',
      'Gymnopédie n° 1',
      'Ode à la joie',
      'lesson',
      'discord',
      'streak',
      'profile',
      'settings',
    ]);
  });

  testWidgets('the desktop shows the week and the invitation', (tester) async {
    final actions = await pump(tester, size: desktop);
    expect(find.text('4 days out of 7'), findsOneWidget);
    await tester.tap(find.byTooltip('Resume Frère Jacques'));
    await tester.tap(find.text('Join'));
    // The whole card of the week opens the streak, and a whole tile its piece.
    await tester.tap(find.text('This week'));
    await tester.tap(find.text('Menuet en sol'));
    expect(actions, ['Frère Jacques', 'discord', 'streak', 'Menuet en sol']);
  });

  testWidgets('the drums show the kit instead of the lesson', (tester) async {
    for (final size in [phone, desktop]) {
      final actions = await pump(tester, size: size, drums: true);
      expect(find.text('Next lesson'), findsNothing);
      await tester.tap(find.textContaining('Set up'));
      expect(actions, ['kit']);
    }
  });

  testWidgets('the community disappears when it cannot be opened', (
    tester,
  ) async {
    for (final size in [phone, desktop]) {
      await pump(tester, size: size, community: false);
      expect(find.byIcon(Icons.discord), findsNothing);
    }
  });

  testWidgets('scores are read out loud', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, size: phone);
    expect(find.bySemanticsLabel('Best score: 45%'), findsOneWidget);
    expect(find.bySemanticsLabel('Best score: 94%'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('the first day suggests pieces and a lesson', (tester) async {
    for (final size in [phone, desktop]) {
      final actions = await pump(tester, size: size, first: 0);
      await tester.tap(find.text('Choose a piece'));
      await tester.tap(find.byTooltip('Play Menuet en sol'));
      await tester.tap(find.text('Start'));
      expect(actions, ['choose', 'Menuet en sol', 'lesson']);
    }
    expect(find.text('Play a first day'), findsOneWidget);
  });

  testWidgets('the first day of the drums shows the kit', (tester) async {
    final actions = await pump(tester, size: phone, first: 0, drums: true);
    expect(find.text('Your kit, 4 pieces'), findsOneWidget);
    await tester.tap(find.text('Set up the kit'));
    expect(actions, ['kit']);
  });

  testWidgets('one to four pieces are completed with included ones', (
    tester,
  ) async {
    for (final size in [phone, desktop]) {
      final actions = await pump(tester, size: size, first: 1);
      expect(find.text('No score yet'), findsOneWidget);
      expect(find.textContaining('%'), findsNothing);
      expect(find.textContaining('To discover'), findsNWidgets(3));
      await tester.tap(find.text('Resume'));
      expect(actions, ['Arabesque n° 1']);

      await pump(tester, size: size, first: 3);
      expect(find.text('45%'), findsOneWidget);
      expect(find.text('No score yet'), findsOneWidget);
      expect(find.textContaining('To discover'), findsOneWidget);
    }
  });

  testWidgets('drums that are not connected lead to the help', (tester) async {
    for (final size in [phone, desktop]) {
      var actions = await pump(
        tester,
        size: size,
        drums: true,
        connected: false,
      );
      expect(find.textContaining('ot connected'), findsOneWidget);
      await tester.tap(find.text('Help'));
      expect(actions, ['kit']);
      actions = await pump(
        tester,
        size: size,
        drums: true,
        connected: false,
        first: 0,
      );
      expect(find.text('Your kit'), findsOneWidget);
      await tester.tap(find.text('How to connect?'));
      expect(actions, ['kit']);
    }
  });

  testWidgets('a guest has sign-in and settings in the phone header', (
    tester,
  ) async {
    final actions = await pump(tester, size: phone, first: 0, guest: true);
    expect(find.byIcon(Icons.person), findsNothing);
    await tester.tap(find.byIcon(Icons.login));
    await tester.tap(find.byIcon(Icons.settings));
    expect(actions, ['sign in', 'settings']);
    // No streak without an account, so the week is not a button.
    await pump(tester, size: desktop, first: 0, guest: true);
    expect(find.text('This week'), findsOneWidget);
    expect(find.byKey(const Key('home-week')), findsNothing);
  });

  testWidgets('offline, a piece that is absent cannot be played', (
    tester,
  ) async {
    for (final size in [phone, desktop]) {
      await pump(tester, size: size, offline: true);
      expect(find.textContaining('with the network'), findsOneWidget);
      expect(find.byTooltip('Replay Menuet en sol'), findsNothing);
      expect(find.byTooltip('Replay Ode à la joie'), findsOneWidget);
      expect(find.textContaining('Offline'), findsOneWidget);
      expect(find.byIcon(Icons.discord), findsNothing);
    }
  });

  testWidgets('the phone header keeps its order at the right, the community '
      'there or not', (tester) async {
    final ends = <double>{};
    for (final community in [true, false]) {
      for (final drums in [false, true]) {
        await pump(tester, size: phone, community: community, drums: drums);
        final boxes = [
          if (community) find.text('Discord'),
          find.byKey(const Key('home-streak')),
          find.byKey(const Key('home-profile')),
          find.byKey(const Key('home-settings')),
        ].map(tester.getRect).toList();
        for (var i = 1; i < boxes.length; i++) {
          expect(boxes[i - 1].right, lessThan(boxes[i].left));
        }
        ends.add(boxes.last.right);
      }
    }
    expect(ends, hasLength(1));
  });

  testWidgets('offline on a phone, the notice is the drawn sentence, or its '
      'first words when it needs more than two lines', (tester) async {
    final semantics = tester.ensureSemantics();
    final shortened = <String>{};
    for (final language in ['en', 'fr', 'es', 'it']) {
      final l10n = lookupAppLocalizations(Locale(language));
      for (final size in const [Size(589, 320), Size(662, 360), phone]) {
        for (final textScale in [1.0, 1.3]) {
          for (final drums in [false, true]) {
            for (final first in [0, 3]) {
              await pump(
                tester,
                size: size,
                language: language,
                textScale: textScale,
                drums: drums,
                first: first,
                offline: true,
              );
              final reason = '$language $size $textScale $first';
              final sentence = first == 0
                  ? l10n.homeOfflinePlayShort
                  : l10n.homeOfflineKeptShort;
              final whole = find.text(sentence).evaluate().isNotEmpty;
              if (!whole) shortened.add(reason);
              final words = find.text(whole ? sentence : l10n.homeOffline);
              final text = tester.renderObject<RenderParagraph>(
                find.descendant(of: words, matching: find.byType(RichText)),
              );
              final lines = text
                  .getBoxesForSelection(
                    TextSelection(
                      baseOffset: 0,
                      extentOffset: text.text.toPlainText().length,
                    ),
                  )
                  .map((box) => box.top)
                  .toSet();
              expect(lines.length, lessThanOrEqualTo(whole ? 2 : 1));
              expect(
                find.bySemanticsLabel(sentence),
                findsOneWidget,
                reason: reason,
              );

              final chip = tester.getRect(find.byType(StatusChip));
              final inside = tester.getRect(words);
              expect(inside.top - chip.top, greaterThan(1.9), reason: reason);
              expect(chip.bottom - inside.bottom, greaterThan(1.9));
              expect(chip.height, lessThanOrEqualTo(42.01), reason: reason);
              final streak = find.byKey(const Key('home-streak'));
              expect(
                chip.right,
                lessThan(tester.getRect(streak).left),
                reason: reason,
              );
              expect(
                tester.getRect(find.byKey(const Key('home-settings'))).right,
                lessThanOrEqualTo(size.width),
              );
            }
          }
        }
      }
    }
    // The drawn phone keeps the drawn sentence, a small one cannot.
    expect(shortened.where((at) => at.contains('$phone 1.0')), isEmpty);
    expect(shortened, contains('fr ${const Size(589, 320)} 1.0 3'));
    semantics.dispose();
  });

  // An overflow fails the test by itself.
  testWidgets('fits small and tall screens, in every language', (tester) async {
    for (final language in ['en', 'fr', 'es', 'it']) {
      for (final drums in [false, true]) {
        for (final size in const [
          Size(589, 320),
          Size(662, 360),
          phone,
          Size(824, 768),
          Size(832, 1366),
          desktop,
        ]) {
          for (final first in [null, 0, 1, 3]) {
            for (final offline in [false, true]) {
              await pump(
                tester,
                size: size,
                drums: drums,
                language: language,
                first: first,
                offline: offline,
              );
            }
          }
        }
      }
    }
  });

  testWidgets('fits with texts at 130 %', (tester) async {
    for (final size in const [Size(662, 360), phone, Size(824, 768), desktop]) {
      for (final drums in [false, true]) {
        for (final first in [null, 0, 1, 3]) {
          await pump(
            tester,
            size: size,
            drums: drums,
            textScale: 1.3,
            first: first,
          );
        }
      }
    }
  });
}
