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
import 'package:music/components/opening_bar.dart';
import 'package:music/components/opening_message.dart';
import 'package:music/components/opening_strip.dart';
import 'package:music/components/player_controls.dart';
import 'package:music/painters/partition_painter.dart';
import 'package:music/painters/staff_painter.dart';
import 'package:music/painters/synthesia_painter.dart';
import 'package:music/src/rust/api/musicxml.dart' show ScoreDocument;
import 'package:music/state/performance_scoring.dart';
import 'package:music/state/player_data.dart';
import 'package:music/widgets/drum_surface.dart';
import 'package:music/widgets/hand_chips.dart';
import 'package:music/widgets/live_score.dart';
import 'package:music/widgets/player_opening.dart';

import '../support/notation_fakes.dart';
import '../support/opening_document.dart';
import '../support/player_harness.dart';

const _formats = {
  'phone': (Size(956, 440), TargetPlatform.iOS),
  'small phone': (Size(667, 375), TargetPlatform.iOS),
  'tablet': (Size(1376, 1032), TargetPlatform.iOS),
  'small tablet': (Size(1024, 744), TargetPlatform.iOS),
  'computer': (Size(1440, 900), TargetPlatform.macOS),
};

/// How a piece about to start is announced on the falling notes of the piano, on
/// the staff of the drums and on the full page: what the drawings say it may cover, and nothing else.
void main() {
  final ready = find.byKey(const Key('opening-ready'));
  final unplugged = find.byKey(const Key('opening-unplugged'));
  final bar = find.byType(OpeningBar);
  final page = find.byKey(const Key('partition-canvas'));
  final staff = find.byWidgetPredicate(
    (w) => w is CustomPaint && w.painter is StaffPainter,
  );

  Future<PlayerHarness> open(
    WidgetTester t, {
    required String format,
    required ScoreDocument document,
    required RenderMode mode,
    String? port = 'TD-17',
    Locale locale = const Locale('en'),
    double text = 1,
  }) async {
    final (size, platform) = _formats[format]!;
    debugDefaultTargetPlatformOverride = platform;
    t.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(t.platformDispatcher.clearAllTestValues);
    final h = PlayerHarness(t);
    await h.open(size: size, port: port, document: document, locale: locale);
    h.player.setMode(mode);
    await h.settle();
    return h;
  }

  /// The words and the buttons are inside [box], beside each other.
  void expectInside(WidgetTester t, Rect box, {String? reason}) {
    expect(t.takeException(), isNull, reason: reason);
    final strip = find.byType(OpeningStrip);
    final parts = [
      for (final e
          in find.descendant(of: strip, matching: find.byType(Text)).evaluate())
        if (e.findAncestorWidgetOfExactType<FilledButton>() == null &&
            e.findAncestorWidgetOfExactType<ElevatedButton>() == null)
          t.getRect(find.byWidget(e.widget)),
      for (final e
          in find
              .descendant(
                of: strip,
                matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
              )
              .evaluate())
        t.getRect(find.byWidget(e.widget)),
    ];
    expect(parts.length, greaterThanOrEqualTo(2));
    for (final (i, a) in parts.indexed) {
      expect(
        box.expandToInclude(a.deflate(.5)),
        box,
        reason: '$reason: $a in $box',
      );
      for (final b in parts.skip(i + 1)) {
        expect(a.deflate(.5).overlaps(b), isFalse, reason: '$reason: $a on $b');
      }
    }
  }

  for (final format in _formats.keys) {
    final phone = format.contains('phone');
    for (final plugged in [true, false]) {
      final message = plugged ? ready : unplugged;
      final name = '$format, ${plugged ? 'ready' : 'unplugged'}';

      testWidgets('$name: no note of the drums is covered', (t) async {
        for (final (language, text) in [
          ('en', 1.0),
          ('fr', 1.0),
          ('es', 1.0),
          ('it', 1.0),
          ('fr', 1.3),
          ('it', 2.0),
        ]) {
          final h = await open(
            t,
            format: format,
            document: sampleOpenGrooveDocument(),
            mode: RenderMode.staff,
            port: plugged ? 'TD-17' : null,
            locale: Locale(language),
            text: text,
          );
          // The bar at the top does not take large text yet.
          if (text > 1) t.takeException();
          expect(message, findsOneWidget);
          expect(bar, phone ? findsOneWidget : findsNothing);
          final box = t.getRect(phone ? bar : find.byType(PlayerSheetFoot));
          final row = phone
              ? t.getRect(
                  find
                      .descendant(of: bar, matching: find.byType(Material))
                      .first,
                )
              : box;
          expectInside(t, row, reason: '$language x$text');
          final painter = t.widget<CustomPaint>(staff).painter! as StaffPainter;
          final origin = t.getTopLeft(staff);
          final signs = painter.hitIndex!.entries;
          expect(signs, isNotEmpty);
          for (final sign in signs) {
            expect(sign.region.shift(origin).overlaps(row), isFalse);
          }
          if (phone) {
            expect(row.top, greaterThan(t.getRect(staff).bottom));
            expect(t.getRect(find.byType(DrumSurface)).overlaps(row), isTrue);
          }
          await h.close();
        }
        debugDefaultTargetPlatformOverride = null;
      });

      testWidgets('$name: a bar at the top of the falling notes', (t) async {
        for (final (language, text) in [
          ('en', 1.0),
          ('fr', 1.0),
          ('es', 1.0),
          ('it', 1.0),
          ('fr', 1.3),
          ('it', 2.0),
        ]) {
          final h = await open(
            t,
            format: format,
            document: openingDocument(),
            mode: RenderMode.synthesia,
            port: plugged ? 'Piano' : null,
            locale: Locale(language),
            text: text,
          );
          if (text > 1) t.takeException();
          expect(message, findsOneWidget);
          final card = find.descendant(
            of: bar,
            matching: find.byType(Material),
          );
          final box = t.getRect(card.first);
          expectInside(t, box, reason: '$language x$text');
          // Nothing shows through it.
          expect(t.widget<Material>(card.first).color!.a, 1);
          final cascade = t.getRect(find.byKey(const Key('render-area')));
          expect(box.top - cascade.top, phone ? 6 : 12);
          expect(box.center.dx, closeTo(cascade.center.dx, .5));
          // The notes to play stand on the line, with their names; the hands
          // are beside them.
          expect(box.bottom, lessThan(cascade.bottom - (phone ? 60 : 150)));
          for (final hand in find.byType(ColorToggle).evaluate()) {
            expect(
              t.getRect(find.byWidget(hand.widget)).overlaps(box),
              isFalse,
            );
          }
          await h.close();
        }
        debugDefaultTargetPlatformOverride = null;
      });

      if (phone) continue;
      testWidgets('$name: the first line of the page is whole', (t) async {
        for (final (document, text) in [
          (sampleManyMeasureDocument(), 1.0),
          (sampleManyMeasureDocument(), 1.3),
          (sampleOpenGrooveDocument(), 1.0),
        ]) {
          final h = await open(
            t,
            format: format,
            document: document,
            mode: RenderMode.partition,
            port: plugged ? 'Piano' : null,
            text: text,
          );
          if (text > 1) t.takeException();
          final card = t.getRect(
            find.descendant(of: bar, matching: find.byType(Material)).first,
          );
          expectInside(t, card, reason: 'text x$text');
          expect(message, findsOneWidget);
          final painter =
              t.widget<CustomPaint>(page).painter! as PartitionPainter;
          final first = t.getTopLeft(page).dy + painter.systemStride;
          expect(first, lessThan(card.top));
          await h.close();
        }
        debugDefaultTargetPlatformOverride = null;
      });
    }
  }

  testWidgets('the bar leaves as the piece starts, and nothing moves', (
    t,
  ) async {
    final h = await open(
      t,
      format: 'computer',
      document: sampleManyMeasureDocument(),
      mode: RenderMode.partition,
      port: 'Piano',
    );
    List<PageLine>? lines() =>
        (t.widget<CustomPaint>(page).painter! as PartitionPainter).page;
    final before = lines()!;
    expect(before.first.system, 0);
    for (final key in h.data.expectedKeys) {
      h.player.noteOn(key);
    }
    await h.settle(2);
    expect(bar, findsNothing);
    expect(lines(), before);
    await h.close();
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('on the falling notes too, it leaves as the piece starts', (
    t,
  ) async {
    final h = await open(
      t,
      format: 'phone',
      document: openingDocument(),
      mode: RenderMode.synthesia,
      port: 'Piano',
    );
    expect(bar, findsOneWidget);
    for (final key in h.data.expectedKeys) {
      h.player.noteOn(key);
    }
    await h.settle(2);
    expect(bar, findsNothing);
    await h.close();
    debugDefaultTargetPlatformOverride = null;
  });

  for (final format in _formats.keys) {
    final phone = format.contains('phone');
    testWidgets('$format: the hands are at the top, and only while waiting', (
      t,
    ) async {
      final semantics = t.ensureSemantics();
      final h = await open(
        t,
        format: format,
        document: openingDocument(),
        mode: RenderMode.synthesia,
        port: 'Piano',
      );
      final hands = find.byType(HandChips);
      final cascade = t.getRect(find.byKey(const Key('render-area')));
      final notes = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is SynthesiaPainter,
      );
      final music = t.getRect(notes);
      final gap = phone ? 8 : 14;
      void expectNone() {
        expect(hands, findsNothing);
        expect(find.bySemanticsLabel('Left hand'), findsNothing);
        expect(t.getRect(notes), music, reason: 'the music does not move');
      }

      // Waiting: under the bar.
      expect(h.data.armed, isTrue);
      final card = t.getRect(
        find.descendant(of: bar, matching: find.byType(Material)).first,
      );
      expect(t.getRect(hands).left - cascade.left, phone ? 10 : 28);
      expect(t.getRect(hands).top - card.bottom, closeTo(gap, .01));
      expect(
        t.getRect(hands).bottom,
        lessThan(cascade.bottom - (phone ? 60 : 150)),
      );
      expect(find.bySemanticsLabel('Left hand'), findsOneWidget);

      // Playing, then held by Wait Mode on a note.
      for (final key in h.data.expectedKeys) {
        h.player.noteOn(key);
      }
      await h.settle(2);
      expect(h.data.isPlaying, isTrue);
      expect(h.container.read(performanceScorerProvider).active, isTrue);
      expectNone();
      for (var i = 0; i < 200 && !h.data.blocked; i++) {
        await h.settle(1);
      }
      expect(h.data.blocked, isTrue);
      expectNone();

      // Paused during a scored run: under the score, which a phone has in its
      // bar, and not to be touched.
      h.player.togglePlay();
      await h.settle(2);
      expect(h.data.isPlaying, isFalse);
      expect(h.container.read(performanceScorerProvider).active, isTrue);
      expect(bar, findsNothing);
      final score = find.descendant(
        of: find.byWidgetPredicate(
          (w) => w is LiveScore && w.size == LiveScoreSize.surface,
        ),
        matching: find.byType(Text),
      );
      expect(score, phone ? findsNothing : findsNWidgets(2));
      expect(
        t.getRect(hands).top -
            (phone ? cascade.top : t.getRect(score.last).bottom),
        closeTo(phone ? 10 : 14, .01),
      );
      expect(t.widget<HandChips>(hands).onSelected, isNull);
      expect(t.getRect(notes), music);

      // Stopped without a run and without the bar: near the top edge.
      h.container.read(performanceScorerProvider.notifier).cancelRun();
      await h.settle(2);
      expect(t.getRect(hands).top - cascade.top, closeTo(phone ? 10 : 24, .01));
      expect(t.widget<HandChips>(hands).onSelected, isNotNull);
      semantics.dispose();
      await h.close();
      debugDefaultTargetPlatformOverride = null;
    });
  }

  testWidgets('the count before the notes counts as playing', (t) async {
    final h = await open(
      t,
      format: 'phone',
      document: openingDocument(),
      mode: RenderMode.synthesia,
      port: 'Piano',
    );
    expect(find.byType(HandChips), findsOneWidget);
    h.player
      ..toggleWaitMode()
      ..startPlayback();
    expect(h.data.waitMode, isFalse);
    await h.settle(2);
    expect(h.data.countdownMs, greaterThan(0));
    expect(find.byType(HandChips), findsNothing);
    await h.close();
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('a piece on one staff has no hands to choose', (t) async {
    final h = await open(
      t,
      format: 'phone',
      document: sampleManyMeasureDocument(),
      mode: RenderMode.synthesia,
      port: 'Piano',
    );
    expect(h.data.hasMultipleStaves, isFalse);
    expect(bar, findsOneWidget);
    expect(find.byType(HandChips), findsNothing);
    await h.close();
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('the falling strokes of the drums keep their card', (t) async {
    final h = await open(
      t,
      format: 'phone',
      document: sampleOpenGrooveDocument(),
      mode: RenderMode.synthesia,
    );
    expect(find.byType(OpeningMessage), findsOneWidget);
    expect(bar, findsNothing);
    await h.close();
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('a passage that would start under the bar heads the page', (
    t,
  ) async {
    final h = await open(
      t,
      format: 'computer',
      document: sampleManyMeasureDocument(),
      mode: RenderMode.partition,
      port: 'Piano',
    );
    PartitionPainter painter() =>
        t.widget<CustomPaint>(page).painter! as PartitionPainter;
    final rows = painter().page!.length;
    final measure = painter().systems[rows - 1].measures.first;
    h.player
      ..setPracticeRange(measure, measure)
      ..arm();
    await h.settle();
    expect(bar, findsOneWidget);
    final line = painter().page!.singleWhere((l) => l.system == rows - 1);
    final top = t.getTopLeft(page).dy;
    expect(
      top + line.top + line.height,
      lessThan(
        t
            .getRect(
              find.descendant(of: bar, matching: find.byType(Material)).first,
            )
            .top,
      ),
    );
    await h.close();
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('from the page, playing on the screen shows the keyboard', (
    t,
  ) async {
    final h = await open(
      t,
      format: 'tablet',
      document: sampleManyMeasureDocument(),
      mode: RenderMode.partition,
      port: null,
    );
    await h.tap('opening-on-screen');
    expect(bar, findsNothing);
    expect(find.byKey(const Key('onscreen-keyboard')), findsOneWidget);
    expect(ready, findsOneWidget);
    await h.close();
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('a phone set to the page shows the row of the staff', (t) async {
    final h = await open(
      t,
      format: 'phone',
      document: sampleGrandStaffDocument(),
      mode: RenderMode.partition,
      port: 'Piano',
    );
    expect(find.byType(PlayerSheetFoot), findsOneWidget);
    expect(ready, findsOneWidget);
    expect(bar, findsNothing);
    await h.close();
    debugDefaultTargetPlatformOverride = null;
  });
}
