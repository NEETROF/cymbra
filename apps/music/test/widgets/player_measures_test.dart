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
import 'package:flutter_test/flutter_test.dart';
import 'package:music/components/measure_bar.dart';
import 'package:music/state/measure_notes.dart';
import 'package:music/state/notation_notifier.dart';
import 'package:music/state/performance_scoring.dart';
import 'package:music/state/player_data.dart';
import 'package:music/theme/cymbra_tokens.dart';
import 'package:music/widgets/hand_chips.dart';
import 'package:music/widgets/live_score.dart';

import '../support/notation_fakes.dart';
import '../support/player_harness.dart';

MeasureBar _bar(WidgetTester tester) =>
    tester.widget<MeasureBar>(find.byType(MeasureBar));

void main() {
  group('notes per measure', () {
    TimedNote note(int startMs) =>
        TimedNote(pitch: 60, startMs: startMs, durationMs: 100);

    test('counts the notes that start in each measure', () {
      final data = PlayerData(
        notes: [note(0), note(500), note(1000), note(2999)],
        measureStartMs: const [0, 1000, 2000],
        songEndMs: 3000,
      );
      expect(notesPerMeasure(data), [2, 1, 1]);
    });

    test('counts a repeated measure once', () {
      final data = PlayerData(
        notes: [note(0), note(500), note(1000), note(1500), note(2000)],
        measureStartMs: const [0, 1000, 2000],
        writtenMeasureOf: const [0, 0, 1],
        writtenMeasureCount: 2,
        songEndMs: 3000,
      );
      expect(notesPerMeasure(data), [2, 1]);
    });

    test('is empty without a table of measures', () {
      expect(notesPerMeasure(PlayerData(notes: [note(0)])), isEmpty);
    });

    test('gives the range of the piece', () {
      expect(pitchesUsed(const []), isNull);
      expect(
        pitchesUsed(const [
          TimedNote(pitch: 64, startMs: 0, durationMs: 1),
          TimedNote(pitch: 40, startMs: 0, durationMs: 1),
          TimedNote(pitch: 81, startMs: 0, durationMs: 1),
        ]),
        (40, 81),
      );
    });
  });

  testWidgets('the measures follow the piece, and stop with it', (
    tester,
  ) async {
    final h = PlayerHarness(tester);
    await h.open(document: sampleFourMeasureDocument());
    expect(_bar(tester).notes, hasLength(4));
    expect(_bar(tester).current, 0);
    expect(find.textContaining('4 measures'), findsOneWidget);

    h.player
      ..toggleWaitMode()
      ..setPlaying(true);
    // The player ignores a jump, so the piece runs frame by frame.
    for (var i = 0; i < 170; i++) {
      h.player.advance(50);
    }
    await tester.pump();
    expect(_bar(tester).current, 2);
    expect(find.textContaining('measure 3 of 4'), findsOneWidget);

    h.player.setPlaying(false);
    await h.settle();
    expect(_bar(tester).current, 2);
    await h.close();
  });

  testWidgets('sliding along the measures proposes that passage', (
    tester,
  ) async {
    final h = PlayerHarness(tester);
    await h.open(document: sampleFourMeasureDocument());
    final box = tester.getRect(find.byType(MeasureBar));
    double at(int measure) => box.left + box.width * (measure + .5) / 4;

    // From right to left: the order does not matter.
    final finger = await tester.startGesture(Offset(at(2), box.center.dy));
    await finger.moveTo(Offset(at(2) - 30, box.center.dy));
    await finger.moveTo(Offset(at(1), box.center.dy));
    await finger.up();
    await h.settle();

    expect(
      tester.widget<Text>(find.byKey(const Key('measure-select-range'))).data,
      'Bars 2 and 3',
    );
    expect(h.data.hasPracticeRange, isFalse, reason: 'only proposed');
    await h.tap('measure-select-confirm');
    await h.settle();
    expect(h.data.isSelectiveRun, isTrue);
    expect(_bar(tester).range, (1, 2));
    await h.close();
  });

  testWidgets('a mere touch on a measure proposes it', (tester) async {
    final h = PlayerHarness(tester);
    await h.open(document: sampleFourMeasureDocument());
    h.player.setPlaying(true);
    final box = tester.getRect(find.byType(MeasureBar));
    await tester.tapAt(Offset(box.left + box.width * 2.5 / 4, box.center.dy));
    await h.settle();

    expect(h.data.isPlaying, isFalse);
    expect(
      tester.widget<Text>(find.byKey(const Key('measure-select-range'))).data,
      'Bar 3',
    );
    expect(h.data.hasPracticeRange, isFalse, reason: 'only proposed');
    await h.close();
  });

  testWidgets('touching a hand turns it off, never both', (tester) async {
    final h = PlayerHarness(tester);
    await h.open(document: sampleGrandStaffDocument());
    expect(h.data.selectedHands, Hand.both);

    await h.tap(find.text('Left hand'));
    expect(h.data.selectedHands, Hand.right);
    await h.tap(find.text('Right hand'));
    expect(h.data.selectedHands, Hand.right, reason: 'one hand always stays');
    await h.tap(find.text('Left hand'));
    expect(h.data.selectedHands, Hand.both);

    h.player.setMode(RenderMode.staff);
    await h.settle();
    expect(find.byType(HandChips), findsOneWidget);
    h.player.setMode(RenderMode.partition);
    await h.settle();
    expect(find.byType(HandChips), findsNothing);
    await h.close();
  });

  testWidgets('another hand waits for its own first note', (tester) async {
    final h = PlayerHarness(tester);
    await h.open();
    // Moved on, then paused, without a scored run.
    h.player.arm();
    h.container.read(performanceScorerProvider.notifier).cancelRun();
    await h.tap(find.text('Left hand'));
    expect(h.data.selectedHands, Hand.right);
    expect(h.data.armed, isTrue);
    expect(h.data.isPlaying, isFalse);
    await h.close();
  });

  for (final mode in [RenderMode.synthesia, RenderMode.staff]) {
    testWidgets('a touch on a hand leaves a scored run alone (${mode.name})', (
      tester,
    ) async {
      final h = PlayerHarness(tester);
      await h.open();
      h.player.setMode(mode);
      for (final key in h.data.expectedKeys) {
        h.player.noteOn(key);
      }
      await h.settle(2);
      expect(h.container.read(performanceScorerProvider).active, isTrue);

      if (mode == RenderMode.synthesia) {
        // The falling notes have the hands only while the piece does not run.
        expect(find.text('Left hand'), findsNothing);
        h.player.togglePlay();
        await h.settle(2);
      }
      await h.tap(find.text('Left hand'));
      expect(h.data.selectedHands, Hand.both);
      expect(h.container.read(performanceScorerProvider).active, isTrue);
      expect(h.data.isPlaying, mode == RenderMode.staff);
      await h.close();
    });
  }

  for (final (size, mode) in const [
    (Size(667, 375), RenderMode.synthesia),
    (Size(812, 375), RenderMode.staff),
    (Size(720, 700), RenderMode.staff),
    (Size(1024, 768), RenderMode.staff),
  ]) {
    for (final (instrument, document) in [
      ('piano', null),
      ('drums', sampleDrumDocument()),
    ]) {
      testWidgets('$instrument: a score covers no control ($size)', (
        tester,
      ) async {
        final h = PlayerHarness(tester);
        await h.open(document: document, size: size);
        h.player.setMode(mode);
        for (final key in h.data.expectedKeys) {
          h.player.noteOn(key);
        }
        await h.settle(2);
        expect(tester.takeException(), isNull);
        // "100 %", the widest one.
        final score = tester.getRect(find.byType(LiveScore));
        expect(score.width, greaterThan(20));
        for (final control in [
          find.byTooltip('Back to library'),
          find.byKey(const Key('back-to-start')),
          find.byKey(const Key('play-pause')),
          find.byTooltip('Slow down'),
          find.byTooltip('Speed up'),
          find.byKey(const Key('wait-mode')),
          find.byTooltip('Settings'),
        ]) {
          expect(control.hitTestable(), findsOneWidget);
          expect(
            tester.getRect(control).overlaps(score),
            isFalse,
            reason: '$control',
          );
        }
        await h.close();
      });
    }
  }

  testWidgets('the score stands over the cascade, and beside the title on the '
      'staff', (tester) async {
    final h = PlayerHarness(tester);
    await h.open(document: sampleFourMeasureDocument());
    expect(find.byType(LiveScore), findsNothing, reason: 'not started');

    h.player
      ..toggleWaitMode()
      ..setPlaying(true);
    await h.settle(2);
    expect(find.text('100%'), findsNWidgets(2), reason: 'speed and score');
    expect(find.text('right notes'), findsOneWidget);

    // The first note of the piece, played on time.
    final first = h.data.notes.first;
    h.container.read(performanceScorerProvider.notifier).noteOn(first.pitch, (
      emission: first.startMs.toDouble(),
      heard: first.startMs.toDouble(),
    ), waitMode: false);
    h.container.read(performanceScorerProvider.notifier).noteOn(
      first.pitch + 1,
      (emission: first.startMs.toDouble(), heard: first.startMs.toDouble()),
      waitMode: false,
    );
    await h.settle(2);
    expect(h.container.read(performanceScorerProvider).combo, 0);

    h.player.setMode(RenderMode.staff);
    await h.settle(2);
    final score = tester.getRect(find.byType(LiveScore));
    expect(
      score.bottom,
      lessThan(tester.getRect(find.byKey(const Key('render-area'))).top),
    );
    expect(find.textContaining('right notes'), findsNothing);
    await h.close();
  });

  testWidgets('the player follows the theme of the app', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final h = PlayerHarness(tester);
    await h.open();
    expect(
      tester.element(find.byType(MeasureBar)).tokens.background,
      CymbraTokens.light.background,
    );
    await h.close();
  });

  testWidgets('a new passage counts its notes, whatever is practised now', (
    tester,
  ) async {
    final h = PlayerHarness(tester);
    await h.open(document: sampleFourMeasureDocument());
    h.player.setPracticeRange(0, 0);
    await h.settle();
    _bar(tester).onRange!(2, 3);
    await h.settle(12);
    expect(find.textContaining('2 notes'), findsOneWidget);
    await h.close();
  });

  testWidgets('one page at a time lays the lines out', (tester) async {
    final h = PlayerHarness(tester);
    await h.open(document: sampleFourMeasureDocument());
    h.player.setMode(RenderMode.partition);
    await h.settle();
    final widths = <double>[];
    h.container.listen(
      notationProvider.select((n) => n.availableWidth),
      (_, width) => widths.add(width),
    );
    final own = h.container.read(notationProvider).availableWidth;
    _bar(tester).onRange!(0, 1);
    await h.settle(12);
    expect(widths.length, lessThanOrEqualTo(1), reason: 'opening');

    widths.clear();
    await h.tap(find.byTooltip('Back'));
    await h.settle(12);
    expect(widths.length, lessThanOrEqualTo(1), reason: 'closing');
    expect(h.container.read(notationProvider).availableWidth, own);
    await h.close();
  });
}
