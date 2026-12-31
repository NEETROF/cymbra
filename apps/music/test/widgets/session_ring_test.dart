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

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/components/practice_ring.dart';
import 'package:music/screens/player_screen.dart';
import 'package:music/state/daily_session.dart';
import 'package:music/state/lesson_context.dart';
import 'package:music/state/player_data.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/state/today_ledger.dart';
import 'package:music/widgets/player_bar.dart';
import 'package:music/widgets/session_ring.dart';

import '../support/daily_session_fakes.dart';
import '../support/player_harness.dart';

final _ring = find.byKey(const Key('session-ring'));
final _check = find.byKey(const Key('session-check'));

void main() {
  Future<PlayerHarness> open(
    WidgetTester tester, {
    CatalogEntry inSession = kHarnessPiece,
    Size size = const Size(1400, 900),
  }) async {
    final h = PlayerHarness(tester);
    await h.open(size: size, overrides: pieceOfTheDay(inSession));
    return h;
  }

  Future<void> play(PlayerHarness h, Duration time) async {
    await h.container
        .read(todayLedgerProvider.notifier)
        .practise(sessionPieceId(kHarnessPiece), time);
    await h.settle(16);
  }

  double shown(WidgetTester tester) =>
      tester.widget<PracticeDial>(find.byType(PracticeDial)).value;

  testWidgets('fills over three minutes, then a check that stays', (
    tester,
  ) async {
    final h = await open(tester);
    expect(shown(tester), 0);
    await play(h, const Duration(minutes: 1));
    expect(shown(tester), closeTo(1 / 3, .001));
    final views = tester.getRect(find.byTooltip('Settings'));
    await play(h, const Duration(minutes: 2));
    expect(_ring, findsNothing);
    expect(_check, findsOneWidget);
    await tester.pump(const Duration(minutes: 1));
    await h.settle();
    expect(_check, findsOneWidget);
    // The bar does not move under the finger.
    expect(tester.getRect(find.byTooltip('Settings')), views);
    await h.close();
  });

  testWidgets('a piece already done opens with its check, which says so', (
    tester,
  ) async {
    final h = PlayerHarness(tester);
    await h.open(
      size: const Size(1400, 900),
      overrides: pieceOfTheDay(kHarnessPiece, done: true),
    );
    expect(_ring, findsNothing);
    expect(shown(tester), 1);
    h.player.startPlayback();
    await h.settle();
    await tester.longPress(_check);
    await h.settle();
    expect(h.data.isPlaying, isFalse);
    expect(find.textContaining('already counts for today'), findsOneWidget);
    expect(find.text('Piece done'), findsOneWidget);
    await h.tap('notation-help-close');
    expect(find.byType(PracticeBubble), findsNothing);
    await h.close();
  });

  testWidgets('goes on from what was played before', (tester) async {
    final h = await open(tester);
    await play(h, const Duration(minutes: 2));
    await tester.pumpWidget(const SizedBox());
    expect(
      h.container.read(piecePracticeProvider)?.played,
      const Duration(minutes: 2),
    );
    await h.close();
  });

  testWidgets('an upright small tablet has it beside the settings', (
    tester,
  ) async {
    final h = await open(tester, size: const Size(744, 1133));
    expect(tester.takeException(), isNull);
    final ring = tester.getRect(_ring);
    final settings = tester.getRect(find.byTooltip('Settings'));
    expect(ring.center.dy, closeTo(settings.center.dy, 1));
    expect(ring.right, lessThanOrEqualTo(settings.left));
    await h.close();
  });

  testWidgets('is not there for another piece', (tester) async {
    final h = await open(
      tester,
      inSession: const CatalogEntry(
        id: 'other',
        title: 'Other',
        composer: '',
        assetPath: '',
        level: PracticeLevel.beginner,
      ),
    );
    expect(find.byType(PlayerScreen), findsOneWidget);
    expect(find.byType(SessionRing), findsNothing);
    await h.close();
  });

  testWidgets('is not there in a lesson', (tester) async {
    final h = await open(tester);
    expect(_ring, findsOneWidget);
    h.player.state = h.data.copyWith(
      lessonContext: LessonContext(
        hands: Hand.both,
        speed: 1,
        waitMode: true,
        metronome: false,
        readingAid: NoteReadingAid.off,
        passPct: 60,
        onResult: (_) {},
      ),
    );
    await h.settle();
    expect(find.byType(SessionRing), findsNothing);
    await h.close();
  });

  testWidgets('a long press pauses the piece and says what it is', (
    tester,
  ) async {
    final h = await open(tester);
    await play(h, const Duration(minutes: 1));
    h.player.startPlayback();
    await h.settle();
    expect(h.data.isPlaying, isTrue);
    await tester.tap(_ring);
    await h.settle();
    expect(find.byType(PracticeBubble), findsNothing);
    expect(h.data.isPlaying, isTrue);

    await tester.longPress(_ring);
    await h.settle();
    expect(h.data.isPlaying, isFalse);
    expect(find.text('Today’s session'), findsOneWidget);
    expect(find.text('2 more minutes'), findsOneWidget);
    // Beside it, or its cross.
    await tester.tapAt(const Offset(200, 600));
    await h.settle();
    expect(find.byType(PracticeBubble), findsNothing);
    await tester.longPress(_ring);
    await h.settle();
    await h.tap('notation-help-close');
    expect(find.byType(PracticeBubble), findsNothing);
    await h.close();
  });

  for (final (size, platform) in const [
    (Size(956, 440), TargetPlatform.iOS),
    (Size(667, 375), TargetPlatform.iOS),
    (Size(1376, 1032), TargetPlatform.iOS),
    (Size(1133, 744), TargetPlatform.iOS),
    (Size(1024, 744), TargetPlatform.iOS),
    (Size(744, 1133), TargetPlatform.iOS),
    (Size(640, 800), TargetPlatform.macOS),
    (Size(1440, 900), TargetPlatform.macOS),
  ]) {
    for (final scale in const [1.0, 2.0]) {
      testWidgets('has its room in the bar, $size, text x$scale', (
        tester,
      ) async {
        debugDefaultTargetPlatformOverride = platform;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        final h = await open(tester, size: size);
        final ring = tester.getRect(find.byType(SessionRing));
        final bar = find.byType(PlayerBar);
        for (final key in const [
          'play-pause',
          'back-to-start',
          'speed',
          'wait-mode',
        ]) {
          final other = tester.getRect(
            find.descendant(of: bar, matching: find.byKey(Key(key))),
          );
          expect(ring.overlaps(other), isFalse, reason: key);
        }
        expect(
          ring.overlaps(tester.getRect(find.byTooltip('Settings'))),
          isFalse,
        );
        await tester.longPress(_ring);
        await h.settle();
        final bubble = tester.getRect(find.byType(PracticeBubble));
        expect((Offset.zero & size).contains(bubble.topLeft), isTrue);
        expect(bubble.right, lessThanOrEqualTo(size.width));
        expect(bubble.bottom, lessThanOrEqualTo(size.height));
        expect(tester.takeException(), isNull);
        await h.close();
        debugDefaultTargetPlatformOverride = null;
      });
    }
  }
}
