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

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/components/swap_window.dart';
import 'package:music/screens/swap_window.dart';
import 'package:music/state/app_area.dart';
import 'package:music/state/practice_places.dart';
import 'package:music/state/recent_pieces.dart';

import '../support/localized.dart';
import '../support/played_samples.dart';

/// The two windows that change a piece in progress (change:
/// add-music-practice-places).
void main() {
  final day = DateTime(2026, 12, 15, 12);
  final arriving = drawnEntry('Lettre à Élise');

  List<PlayedPiece> three({PartBest? part}) => [
    playedSample(
      'Arabesque n° 1',
      day,
      part == null ? [45] : [],
      holds: true,
      part: part,
    ),
    playedSample('Gymnopédie n° 1', day, [52], holds: true),
    playedSample('Frère Jacques', day, [20], holds: true),
    playedSample('Prélude en mi mineur', day, [35]),
  ];

  late SampleRecentPieces recent;
  late ProviderContainer container;

  /// Runs [action] from a page, once the pieces are there.
  Future<void> pump(
    WidgetTester tester,
    List<PlayedPiece> pieces,
    void Function(BuildContext, WidgetRef) action, {
    Size size = const Size(1000, 900),
    double textScale = 1,
    String language = 'en',
    Set<String> offline = const {},
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    recent = SampleRecentPieces(pieces);
    container = ProviderContainer(
      overrides: playedOverrides(
        () => recent,
        offline: offline,
        toDiscover: [drawnEntry('Menuet en sol'), arriving],
      ),
    );
    addTearDown(container.dispose);
    container
      ..listen(recentPiecesProvider, (_, _) {})
      ..listen(pendingSwapProvider, (_, _) {})
      ..listen(currentAreaProvider, (_, _) {});
    // Nothing of a page shown before stays.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: localizedApp(
          Consumer(
            builder: (context, ref, _) => TextButton(
              onPressed: () => action(context, ref),
              child: const Text('open'),
            ),
          ),
          locale: Locale(language),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Finder choice(String title) => find.descendant(
    of: find.ancestor(of: find.text(title), matching: find.byType(SwapRow)),
    matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
  );

  group('a new piece while the three places are taken', () {
    bool? opens;
    void ask(BuildContext context, WidgetRef ref) => unawaited(
      askForPlace(context, ref, arriving).then((answer) => opens = answer),
    );
    setUp(() => opens = null);

    testWidgets('waits for the choice, then opens', (tester) async {
      await pump(tester, three(), ask);
      expect(find.text('Your 3 spots are taken'), findsOneWidget);
      expect(find.byType(SwapRow), findsNWidgets(3));
      expect(opens, isNull);
      await tester.tap(choice('Frère Jacques'));
      await tester.pumpAndSettle();
      expect(opens, isTrue);
      // The place changes hands when the piece starts, not before.
      expect(recent.swaps, isEmpty);
      expect(
        container.read(pendingSwapProvider.notifier).leavingFor(arriving.id),
        'catalog-Frère Jacques',
      );
    });

    testWidgets('does not open when the three are kept', (tester) async {
      await pump(tester, three(), ask);
      await tester.tap(find.text('Keep my 3 pieces'));
      await tester.pumpAndSettle();
      expect(opens, isFalse);
      expect(container.read(pendingSwapProvider), isNull);
      // Nor when the window is left by its side.
      opens = null;
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(opens, isFalse);
    });

    testWidgets('one hand says what is missing', (tester) async {
      for (final (hand, words) in [
        ('right', '85% with the right hand, the left is missing'),
        ('left', '85% with the left hand, the right is missing'),
      ]) {
        await pump(
          tester,
          three(part: (part: (hand: hand, muted: const {}), score: 85)),
          ask,
        );
        expect(find.text(words), findsOneWidget);
        expect(find.textContaining('With both hands'), findsOneWidget);
      }
    });
  });

  testWidgets('nothing is asked for a piece already in progress, nor while a '
      'place is free', (tester) async {
    for (final (pieces, entry) in [
      (three(), drawnEntry('Frère Jacques')),
      (three().skip(1).toList(), arriving),
      // Good enough already: it takes no place.
      (
        [
          ...three(),
          playedSample('Sonatine op. 36 n° 1', day, [66]),
        ],
        drawnEntry('Sonatine op. 36 n° 1'),
      ),
    ]) {
      bool? opens;
      await pump(
        tester,
        pieces,
        (context, ref) => unawaited(
          askForPlace(context, ref, entry).then((answer) => opens = answer),
        ),
      );
      expect(find.byType(SwapWindow), findsNothing);
      expect(opens, isTrue);
    }
  });

  group('from the home', () {
    void swap(BuildContext context, WidgetRef ref) =>
        unawaited(showSwapFromHome(context, ref, three()[1]));

    testWidgets('the pieces set aside come first, then those to discover', (
      tester,
    ) async {
      await pump(tester, three(), swap);
      expect(
        [
          for (final row in tester.widgetList<SwapRow>(find.byType(SwapRow)))
            row.title,
        ],
        ['Prélude en mi mineur', 'Menuet en sol', 'Lettre à Élise'],
      );
      expect(find.textContaining('Your 52% is kept'), findsOneWidget);
      await tester.tap(choice('Menuet en sol'));
      await tester.pumpAndSettle();
      expect(recent.swaps, [
        ('catalog-Gymnopédie n° 1', 'catalog-Menuet en sol'),
      ]);
      expect(find.byType(SwapWindow), findsNothing);
    });

    testWidgets('one that cannot be opened now is not offered', (tester) async {
      await pump(
        tester,
        three(),
        swap,
        offline: {'catalog-Prélude en mi mineur'},
      );
      expect(find.text('Prélude en mi mineur'), findsNothing);
    });

    testWidgets('the piece can be kept, or another found in the catalogue', (
      tester,
    ) async {
      await pump(tester, three(), swap);
      await tester.tap(find.text('Keep Gymnopédie n° 1'));
      await tester.pumpAndSettle();
      expect(find.byType(SwapWindow), findsNothing);
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('See the whole catalogue'));
      await tester.pumpAndSettle();
      expect(recent.swaps, isEmpty);
      expect(container.read(currentAreaProvider), AppArea.catalogue);
    });
  });

  // An overflow fails the test by itself.
  testWidgets(
    'both windows fit small screens, larger texts and every language',
    (tester) async {
      for (final language in ['en', 'fr', 'es', 'it']) {
        for (final size in const [
          Size(589, 320),
          Size(820, 440),
          Size(744, 1133),
        ]) {
          for (final textScale in [1.0, 1.3]) {
            for (final action in <void Function(BuildContext, WidgetRef)>[
              (context, ref) => unawaited(askForPlace(context, ref, arriving)),
              (context, ref) =>
                  unawaited(showSwapFromHome(context, ref, three()[1])),
            ]) {
              await pump(
                tester,
                three(
                  part: (part: (hand: 'right', muted: const {}), score: 85),
                ),
                action,
                size: size,
                textScale: textScale,
                language: language,
              );
              expect(
                tester.takeException(),
                isNull,
                reason: '$language $size $textScale',
              );
              expect(find.byType(SwapWindow), findsOneWidget);
              await tester.pumpWidget(const SizedBox());
            }
          }
        }
      }
    },
  );
}
