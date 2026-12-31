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
import 'package:music/components/floating_notices.dart';
import 'package:music/components/piece_title.dart';
import 'package:music/components/cards.dart';
import 'package:music/components/chips.dart';
import 'package:music/components/discord_invitation.dart';
import 'package:music/components/drum_kit_picture.dart';
import 'package:music/components/opening_staff.dart';
import 'package:music/components/score_bar.dart';
import 'package:music/components/state_panels.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/state/community_invite.dart';
import 'package:music/theme/cymbra_metrics.dart';
import 'package:music/theme/redesign_theme.dart';

import '../support/long_titles.dart';
import '../support/sample_home.dart';

/// No word is broken, no text stands on another or on a button, and, unless
/// [cutAllowed], none ends with dots or leaves the picture or card it is in.
void _checkTexts(
  WidgetTester tester, {
  required bool cutAllowed,
  required String reason,
}) {
  expect(tester.takeException(), isNull, reason: reason);
  Rect place(RenderBox box) => MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  );
  final texts = <(String, Rect)>[];
  for (final text in tester.renderObjectList<RenderParagraph>(
    find.byType(RichText),
  )) {
    final words = text.text.toPlainText();
    // An icon.
    if (words.length < 2) continue;
    final why = '"$words", $reason';
    final at = place(text);
    texts.add((words, at));
    expect(
      text.maxLines == 1 ||
          text.getMinIntrinsicWidth(double.infinity) <= text.size.width + 1,
      isTrue,
      reason: 'broken: $why',
    );
    if (cutAllowed) continue;
    expect(text.didExceedMaxLines, isFalse, reason: 'cut: $why');
    for (
      RenderObject? above = text.parent;
      above != null;
      above = above.parent
    ) {
      if (above is! RenderStack && above is! RenderPhysicalShape) continue;
      final edge = place(above as RenderBox).inflate(.5);
      expect(
        edge.contains(at.topLeft) && edge.contains(at.bottomRight),
        isTrue,
        reason: 'outside: $why',
      );
    }
  }
  for (final kit in tester.renderObjectList<RenderBox>(
    find.byType(DrumKitPicture),
  )) {
    final button = place(
      tester.renderObject(find.byKey(const Key('home-kit'))),
    );
    expect(button.right, lessThanOrEqualTo(place(kit).left), reason: reason);
  }
  final buttons = [
    for (final button in tester.renderObjectList<RenderBox>(
      find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
    ))
      ('a button', place(button)),
  ];
  for (final (index, (words, at)) in texts.indexed) {
    for (final (other, there) in [...texts.skip(index + 1), ...buttons]) {
      final both = at.intersect(there);
      if (other == 'a button' && there.contains(at.center)) continue;
      expect(
        // The lines of two texts, and the area of a touch, are higher than what
        // is seen.
        both.width > 1 && both.height > 7,
        isFalse,
        reason: '"$words" on "$other", $reason',
      );
    }
  }
}

void main() {
  // A small tablet held upright: the home is beside the menu, in one column.
  const upright = Size(744, 1133);

  Future<List<String>> pump(
    WidgetTester tester, {
    required Size size,
    bool drums = false,
    bool community = true,
    String language = 'en',
    double textScale = 1,
    // Null before any piece was played.
    int? places = 3,
    bool partial = false,
    bool connected = true,
    bool guest = false,
    bool offline = false,
    bool onDevice = true,
    bool scored = true,
    bool lesson = true,
    bool pathDone = false,
    bool sessionDone = false,
    String? latest,
    bool long = false,
    bool reminder = false,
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
            body: Padding(
              padding: EdgeInsets.only(left: size == upright ? 200 : 0),
              child: places == null
                  ? sampleFirstDay(
                      drums: drums,
                      connected: connected,
                      guest: guest,
                      offline: offline,
                      lesson: lesson,
                      onAction: actions.add,
                    )
                  : sampleHome(
                      drums: drums,
                      places: places,
                      partial: partial,
                      connected: connected,
                      offline: offline,
                      onDevice: onDevice,
                      scored: scored,
                      pathDone: pathDone,
                      sessionDone: sessionDone,
                      long: long,
                      latest: latest,
                      reminder: reminder ? sampleReminder(actions.add) : null,
                      onAction: actions.add,
                    ),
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

  for (final (name, size) in [
    ('phone', phone),
    ('small phone', const Size(560, 375)),
    ('desktop', desktop),
    ('upright tablet', upright),
  ]) {
    testWidgets('a reminder covers no card nor the menu, $name', (
      tester,
    ) async {
      final actions = await pump(tester, size: size, reminder: true);
      expect(tester.takeException(), isNull);
      final pill = tester.getRect(find.byType(ReminderPill));
      expect(pill.top, greaterThanOrEqualTo(0));
      expect(
        pill.bottom,
        lessThanOrEqualTo(tester.getRect(find.text('Arabesque n° 1')).top),
      );
      if (size == phone) {
        expect(pill.height, 40);
        expect(
          pill.right,
          lessThanOrEqualTo(tester.getRect(find.text('Discord')).left),
        );
      }
      await tester.tap(find.text('Jouer'));
      await tester.tap(
        find.descendant(
          of: find.byType(ReminderPill),
          matching: find.byIcon(Icons.close),
        ),
      );
      expect(actions, ['reminder', 'close reminder']);
    });
  }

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
    expect(find.bySemanticsLabel(RegExp('Best score: 45%.')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('94% · Mastered')), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('the first day suggests pieces and a lesson', (tester) async {
    for (final size in [phone, desktop]) {
      final actions = await pump(tester, size: size, places: null);
      await tester.tap(find.text('Choose a piece'));
      await tester.tap(find.byTooltip('Play Menuet en sol'));
      await tester.tap(find.text('Start'));
      expect(actions, ['choose', 'Menuet en sol', 'lesson']);
    }
    expect(find.text('Play a first day'), findsOneWidget);
  });

  testWidgets('the first day of the drums shows the kit', (tester) async {
    final actions = await pump(tester, size: phone, places: null, drums: true);
    expect(find.text('Your kit'), findsOneWidget);
    await tester.tap(find.text('Set up'));
    expect(actions, ['kit']);
  });

  testWidgets('a free place leads to the catalogue, and included pieces '
      'complete the row', (tester) async {
    for (final size in [phone, desktop]) {
      final actions = await pump(tester, size: size, places: 1);
      if (size == desktop) {
        expect(find.textContaining('To discover'), findsWidgets);
      }
      await tester.tap(find.text('Resume'));
      await tester.tap(find.text('Choose a piece').first);
      expect(actions, ['Arabesque n° 1', 'choose']);

      await pump(tester, size: size, places: 0);
      expect(find.text('Resume'), findsNothing);
      expect(find.text('Choose a piece'), findsWidgets);
    }
  });

  testWidgets('a piece in progress can be set aside, one that is good enough '
      'cannot', (tester) async {
    for (final size in [phone, desktop]) {
      final actions = await pump(tester, size: size);
      await tester.tap(
        find.byTooltip('Swap Gymnopédie n° 1 for another piece'),
      );
      expect(actions, ['swap Gymnopédie n° 1']);
      expect(
        find.byTooltip('Swap Ode à la joie for another piece'),
        findsNothing,
      );
      await tester.tap(find.byKey(const Key('home-scores')));
      expect(actions.last, 'scores');
    }
  });

  testWidgets('a score of one part says what frees the place', (tester) async {
    for (final size in [phone, desktop]) {
      for (final (drums, words) in [
        (false, 'With both hands, 60% frees the spot'),
        (true, 'With the whole kit, 60% frees the spot'),
      ]) {
        await pump(tester, size: size, drums: drums, partial: true);
        expect(find.textContaining('85%'), findsOneWidget);
        expect(find.textContaining(words), findsOneWidget);
      }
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
        places: null,
      );
      expect(find.text('Your kit'), findsOneWidget);
      await tester.tap(find.text('Help'));
      expect(actions, ['kit']);
    }
  });

  testWidgets('a guest has sign-in and settings in the phone header', (
    tester,
  ) async {
    final actions = await pump(tester, size: phone, places: null, guest: true);
    expect(find.byIcon(Icons.person), findsNothing);
    await tester.tap(find.byIcon(Icons.login));
    await tester.tap(find.byIcon(Icons.settings));
    expect(actions, ['sign in', 'settings']);
    // No streak without an account, so the week is not a button.
    await pump(tester, size: desktop, places: null, guest: true);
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

  testWidgets('offline without any played piece on the device, the row holds '
      'what can be played now', (tester) async {
    for (final drums in [false, true]) {
      for (final size in [phone, desktop]) {
        final actions = await pump(
          tester,
          size: size,
          drums: drums,
          offline: true,
          onDevice: false,
        );
        expect(find.text('When back online'), findsOneWidget);
        expect(find.text('Resume'), findsNothing);
        expect(find.text('Playable right now'), findsOneWidget);
        expect(find.text('Replay whenever you like'), findsNothing);
        expect(find.textContaining('To discover'), findsNothing);
        final title = drums ? 'Premiers pas' : 'Ode à la joie';
        await tester.tap(find.byTooltip('Play $title'));
        await tester.tap(find.text('When back online'));
        expect(actions, [title]);
      }
    }
  });

  testWidgets('once every lesson is done, the card leads to the path', (
    tester,
  ) async {
    for (final size in [phone, desktop]) {
      final actions = await pump(tester, size: size, pathDone: true);
      expect(find.text('Path'), findsOneWidget);
      expect(find.text('Next lesson'), findsNothing);
      await tester.tap(find.text('Review'));
      expect(actions, ['lesson']);
    }
  });

  testWidgets('once the goal of the day is reached, the card leads to the '
      'path', (tester) async {
    for (final size in [phone, desktop]) {
      final actions = await pump(tester, size: size, sessionDone: true);
      expect(find.text('That’s it for today'), findsOneWidget);
      expect(find.text('Review'), findsNothing);
      await tester.tap(find.text('See the path'));
      expect(actions, ['lesson']);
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
            for (final places in [null, 3]) {
              await pump(
                tester,
                size: size,
                language: language,
                textScale: textScale,
                drums: drums,
                places: places,
                offline: true,
              );
              final reason = '$language $size $textScale $places';
              final sentence = places == null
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
    expect(shortened, contains('fr ${const Size(589, 320)} 1.3 3'));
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
          for (final places in [null, 0, 1, 2, 3]) {
            for (final offline in [false, true]) {
              await pump(
                tester,
                size: size,
                drums: drums,
                language: language,
                places: places,
                offline: offline,
              );
            }
          }
        }
      }
    }
  });

  // A small phone, a small tablet and a narrower window, without the menu.
  for (final (size, textScales) in const [
    (Size(589, 375), [1.0, 1.3]),
    (Size(824, 768), [1.0, 1.3]),
    (Size(624, 768), [1.0, 1.3]),
    (upright, [1.0, 1.3]),
  ]) {
    for (final textScale in textScales) {
      testWidgets('on the first day at $size with texts at $textScale, the '
          'button to choose a piece is whole and can be reached', (
        tester,
      ) async {
        for (final language in ['en', 'fr', 'es', 'it']) {
          final label = find.text(
            lookupAppLocalizations(Locale(language)).homeChoose,
          );
          for (final (drums, connected) in [
            (false, true),
            (true, true),
            (true, false),
          ]) {
            for (final offline in [false, true]) {
              for (final guest in [false, true]) {
                final actions = await pump(
                  tester,
                  size: size,
                  language: language,
                  textScale: textScale,
                  places: null,
                  drums: drums,
                  connected: connected,
                  offline: offline,
                  guest: guest,
                );
                final reason =
                    '$language, drums: $drums, connected: $connected, '
                    'offline: $offline, guest: $guest';
                final button = find.ancestor(
                  of: label,
                  matching: find.byWidgetPredicate((w) => w is FilledButton),
                );
                final card = tester.getRect(find.byType(EmptyState));
                expect(
                  card.bottom - tester.getRect(button).bottom,
                  greaterThanOrEqualTo(8),
                  reason: reason,
                );
                // The label may take two lines, never in the middle of a word.
                final words = tester.renderObject<RenderParagraph>(
                  find.descendant(of: label, matching: find.byType(RichText)),
                );
                expect(words.didExceedMaxLines, isFalse, reason: reason);
                expect(
                  words.getMinIntrinsicWidth(double.infinity),
                  lessThanOrEqualTo(words.size.width),
                  reason: reason,
                );
                await tester.ensureVisible(button);
                await tester.pump();
                expect(
                  (Offset.zero & size).contains(
                    tester.getRect(button).bottomRight,
                  ),
                  isTrue,
                  reason: reason,
                );
                await tester.tap(button);
                expect(actions, ['choose'], reason: reason);
              }
            }
          }
        }
      });
    }
  }

  // A small tablet and a narrower window, without the menu, and a small tablet
  // held upright.
  for (final size in const [Size(824, 768), Size(624, 768), upright]) {
    for (final textScale in [1.0, 1.3]) {
      testWidgets('with the first pieces at $size with texts at $textScale, '
          'nothing is cut', (tester) async {
        for (final language in ['en', 'fr', 'es', 'it']) {
          for (final (drums, connected, lesson) in [
            (false, true, true),
            (false, true, false),
            (true, true, true),
            (true, false, true),
          ]) {
            for (final places in [null, 0, 1, 2]) {
              for (final offline in [false, true]) {
                for (final guest in [false, true]) {
                  await pump(
                    tester,
                    size: size,
                    language: language,
                    textScale: textScale,
                    places: places,
                    drums: drums,
                    connected: connected,
                    lesson: lesson,
                    offline: offline,
                    guest: guest,
                  );
                  final reason =
                      '$language, drums: $drums, connected: $connected, '
                      'lesson: $lesson, places: $places, offline: $offline, '
                      'guest: $guest';
                  expect(tester.takeException(), isNull, reason: reason);
                  if (offline) {
                    final notice = tester.renderObject<RenderParagraph>(
                      find.descendant(
                        of: find.byType(StatusChip),
                        matching: find.byWidgetPredicate(
                          (w) =>
                              w is RichText && w.text.toPlainText().length > 1,
                        ),
                      ),
                    );
                    expect(
                      notice.getMinIntrinsicWidth(double.infinity),
                      lessThanOrEqualTo(notice.size.width),
                      reason: reason,
                    );
                  } else {
                    final words = tester.renderObject<RenderParagraph>(
                      find.descendant(
                        of: find.byType(DiscordInvitation),
                        matching: find.byWidgetPredicate(
                          (w) =>
                              w is RichText &&
                              w.text.toPlainText().contains('Discord'),
                        ),
                      ),
                    );
                    expect(
                      words.getMaxIntrinsicHeight(words.size.width),
                      lessThanOrEqualTo(words.size.height),
                      reason: reason,
                    );
                  }
                }
              }
            }
          }
        }
      });
    }
  }

  // A small tablet and a narrower window, without the menu, and a small tablet
  // held upright.
  for (final size in const [Size(824, 768), Size(624, 768), upright]) {
    for (final textScale in [1.0, 1.3]) {
      testWidgets('at $size with texts at $textScale, the latest piece keeps '
          'its staff, its score and a whole button', (tester) async {
        for (final language in ['en', 'fr', 'es', 'it']) {
          // In the narrower window the larger texts do not hold in the card of
          // the kit.
          for (final drums in [
            false,
            if (size.width > 800 || textScale == 1) true,
          ]) {
            for (final latest in [
              null,
              'Prélude n° 10 en mi mineur, BWV 855',
            ]) {
              for (final (onDevice, scored) in [
                (true, true),
                (true, false),
                (false, true),
                (false, false),
              ]) {
                final actions = await pump(
                  tester,
                  size: size,
                  language: language,
                  textScale: textScale,
                  drums: drums,
                  latest: latest,
                  onDevice: onDevice,
                  scored: scored,
                );
                final reason =
                    '$language, drums: $drums, latest: $latest, '
                    'on device: $onDevice, scored: $scored';
                expect(tester.takeException(), isNull, reason: reason);
                final title =
                    latest ?? (drums ? 'Groove ouvert' : 'Arabesque n° 1');
                // On two lines when it is long.
                final shown = find.text(title).evaluate().isEmpty
                    ? unbroken(title)
                    : title;
                final card = find.ancestor(
                  of: find.text(shown),
                  matching: find.byType(PaperSurface),
                );
                Finder inCard(Finder what) =>
                    find.descendant(of: card, matching: what);
                RenderParagraph words(String text) =>
                    tester.renderObject<RenderParagraph>(
                      find.descendant(
                        of: inCard(find.text(text)),
                        matching: find.byType(RichText),
                      ),
                    );
                expect(
                  tester.getSize(inCard(find.byType(OpeningStaff))).height,
                  greaterThanOrEqualTo(95),
                  reason: reason,
                );
                // Only a title longer than the card is cut.
                expect(
                  words(drums ? 'Cymbra' : 'Claude Debussy').didExceedMaxLines,
                  isFalse,
                  reason: reason,
                );
                if (size.width > 800 && latest == null) {
                  expect(
                    words(shown).didExceedMaxLines,
                    isFalse,
                    reason: reason,
                  );
                }
                final l10n = lookupAppLocalizations(Locale(language));
                if (scored) {
                  expect(
                    tester.getSize(inCard(find.byType(ScoreBar))).width,
                    greaterThanOrEqualTo(60),
                    reason: reason,
                  );
                } else {
                  expect(
                    words(l10n.homeNoScore).didExceedMaxLines,
                    isFalse,
                    reason: reason,
                  );
                }
                if (!onDevice) {
                  expect(
                    words(l10n.homeWhenBackOnline).didExceedMaxLines,
                    isFalse,
                    reason: reason,
                  );
                  continue;
                }
                expect(
                  words(l10n.homeResume).size.height,
                  lessThan(40),
                  reason: 'on one line, $reason',
                );
                final button = find.byKey(const Key('home-latest'));
                final inside = tester.getRect(card).deflate(8);
                expect(
                  inside.contains(tester.getRect(button).topLeft) &&
                      inside.contains(tester.getRect(button).bottomRight),
                  isTrue,
                  reason: reason,
                );
                await tester.ensureVisible(button);
                await tester.tap(button);
                expect(actions, [title], reason: reason);
              }
            }
          }
        }
      });
    }
  }

  testWidgets('a long title takes two lines, and nothing overflows', (
    tester,
  ) async {
    for (final size in [
      const Size(589, 320),
      const Size(662, 360),
      phone,
      const Size(624, 768),
      const Size(824, 768),
      upright,
      desktop,
    ]) {
      for (final drums in [false, true]) {
        for (final textScale in [1.0, 1.3]) {
          await pump(
            tester,
            size: size,
            drums: drums,
            textScale: textScale,
            long: true,
          );
          final reason = '$size, drums: $drums, texts: $textScale';
          expect(tester.takeException(), isNull, reason: reason);
          for (final short in [
            drums ? 'Groove ouvert' : 'Arabesque n° 1',
            drums ? 'Disco' : 'Gymnopédie n° 1',
            drums ? 'Rock basique' : 'Menuet en sol',
          ]) {
            final title = tester.widget<Text>(
              find.text(unbroken(longTitles[short]!)),
            );
            expect(title.maxLines, 2, reason: '$short, $reason');
          }
        }
      }
    }
  });

  testWidgets('the composer goes under a title that needs the line', (
    tester,
  ) async {
    Future<double> below(Size size, [String? latest]) async {
      await pump(tester, size: size, latest: latest);
      return tester.getTopLeft(find.text('Claude Debussy')).dy -
          tester.getBottomLeft(find.text(latest ?? 'Arabesque n° 1')).dy;
    }

    const long = 'Prélude à l’après-midi d’un faune';
    expect(await below(const Size(824, 768)), isNegative);
    expect(await below(desktop), isNegative);
    expect(await below(const Size(824, 768), long), isNonNegative);
  });

  testWidgets('on a small tablet held upright the cards are one under the '
      'other', (tester) async {
    for (final drums in [false, true]) {
      for (final places in [null, 0, 1, 2, 3]) {
        for (final offline in [false, true]) {
          for (final textScale in [1.0, 1.3]) {
            await pump(
              tester,
              size: upright,
              language: 'es',
              drums: drums,
              places: places,
              offline: offline,
              textScale: textScale,
            );
            final reason =
                'drums: $drums, first: $places, offline: $offline, x$textScale';
            expect(tester.takeException(), isNull, reason: reason);
            final top = find.byType(places == null ? EmptyState : PaperSurface);
            expect(tester.getSize(top.first).width, 492, reason: reason);
            expect(
              find.byType(DiscordInvitation),
              offline ? findsNothing : findsOneWidget,
              reason: reason,
            );
            // The names of the small pieces keep at least their first words.
            for (final paper in tester.widgetList(find.byType(PaperSurface))) {
              expect(
                tester.getSize(find.byWidget(paper)).width,
                greaterThan(140),
                reason: reason,
              );
            }
          }
        }
      }
    }
    // The button of the kit does not stand on a picture there.
    await pump(tester, size: upright, drums: true);
    expect(find.byType(DrumKitPicture), findsNothing);
    await pump(tester, size: const Size(824, 768), drums: true);
    expect(find.byType(DrumKitPicture), findsOneWidget);
  });

  // The names of the pieces are cut at the usual text size, as before.
  for (final textScale in [1.0, 1.15, 1.3]) {
    testWidgets('on a phone with texts at $textScale, nothing overflows, '
        'overlaps or is cut', (tester) async {
      for (final language in ['en', 'fr', 'es', 'it']) {
        for (final size in const [Size(589, 375), Size(662, 360), phone]) {
          for (final drums in [false, true]) {
            for (final offline in [false, true]) {
              for (final (places, onDevice, scored, connected) in [
                (3, true, true, true),
                (3, !offline, true, false),
                (3, true, false, true),
                (3, !offline, false, true),
                for (final places in [null, 0, 1, 2]) ...[
                  (places, true, true, true),
                  if (drums) (places, true, true, false),
                ],
              ]) {
                await pump(
                  tester,
                  size: size,
                  drums: drums,
                  language: language,
                  textScale: textScale,
                  offline: offline,
                  places: places,
                  onDevice: onDevice,
                  scored: scored,
                  connected: connected,
                );
                _checkTexts(
                  tester,
                  cutAllowed: textScale == 1,
                  reason:
                      '$language, $size, drums: $drums, offline: $offline, '
                      'first: $places, on device: $onDevice, scored: $scored',
                );
              }
            }
          }
        }
      }
    });
  }

  testWidgets('fits with texts at 130 %', (tester) async {
    for (final size in const [
      Size(662, 360),
      phone,
      Size(824, 768),
      upright,
      desktop,
    ]) {
      for (final drums in [false, true]) {
        for (final places in [null, 0, 1, 2, 3]) {
          await pump(
            tester,
            size: size,
            drums: drums,
            textScale: 1.3,
            places: places,
          );
        }
      }
    }
  });
}
