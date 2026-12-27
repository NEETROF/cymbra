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
import 'package:music/components/measure_overview.dart';
import 'package:music/components/panel.dart';
import 'package:music/painters/excerpt_painter.dart';
import 'package:music/services/audio_service.dart';
import 'package:music/state/run_review.dart';
import 'package:music/state/session_summary.dart';
import 'package:music/widgets/mistake_replay.dart';

import '../support/fakes.dart';
import '../support/localized.dart';
import '../support/run_fixtures.dart';

void main() {
  late RecordingAudioService audio;
  late List<PracticePassage?> chosen;

  Future<void> open(
    WidgetTester tester,
    RunReview review, {
    Size size = const Size(1440, 900),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // In-memory double: the test reads the sequence of sounded notes.
    audio = RecordingAudioService();
    chosen = [];
    final container = ProviderContainer(
      overrides: [audioServiceProvider.overrideWithValue(audio)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: localizedApp(
          Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async => chosen.add(
                  await showMistakeReplay(
                    context,
                    review,
                    passage: review.passage,
                  ),
                ),
                child: const Text('go'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
  }

  ExcerptPainter excerpt(WidgetTester tester) => tester
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .map((paint) => paint.painter)
      .whereType<ExcerptPainter>()
      .single;

  /// In steps the clock accepts: a longer frame is skipped.
  Future<void> play(WidgetTester tester, int ms) async {
    await tester.tap(find.byKey(const Key('review-play')));
    for (var i = 0; i < ms ~/ 50; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> next(WidgetTester tester, [int times = 1]) async {
    for (var i = 0; i < times; i++) {
      await tester.tap(find.byTooltip('Next mistake'));
      await tester.pumpAndSettle();
    }
  }

  group('one mistake at a time', () {
    testWidgets('opens on the passage and walks through the mistakes', (
      tester,
    ) async {
      final review = pianoRun(PianoRun.passage);
      await open(tester, review);
      expect(find.text('Mistake 1 of 16'), findsOneWidget);
      expect(excerpt(tester).slots, [11, 12]);
      expect(excerpt(tester).ringed, hasLength(1));
      await next(tester);
      expect(find.text('Mistake 2 of 16'), findsOneWidget);
      await tester.tap(find.byTooltip('Previous mistake'));
      await tester.pumpAndSettle();
      expect(find.text('Mistake 1 of 16'), findsOneWidget);
      // Past the passage, the page turns to the measure of the mistake.
      await next(tester, review.mistakes.length - 1);
      expect(find.text('Mistake 16 of 16'), findsOneWidget);
      expect(excerpt(tester).slots, contains(27));
      final last = tester.widget<IconButton>(
        find.ancestor(
          of: find.byIcon(Icons.arrow_forward),
          matching: find.byType(IconButton),
        ),
      );
      expect(last.onPressed, isNull);
    });

    testWidgets('says what happened, and where', (tester) async {
      await open(tester, pianoRunWith(wrongPitch: 76));
      await next(tester, 6);
      expect(find.text('E instead of D'), findsOneWidget);
      expect(find.text('Measure 13, beat 2, right hand'), findsOneWidget);
    });

    testWidgets('gives the distance of a late note', (tester) async {
      await open(tester, pianoRun(PianoRun.passage));
      final late = pianoRun(
        PianoRun.passage,
      ).mistakes.indexWhere((m) => m.kind == MistakeKind.late);
      await next(tester, late);
      expect(find.text('118 ms'), findsOneWidget);
      expect(find.textContaining('late'), findsWidgets);
    });

    testWidgets('shows how long a short note was held', (tester) async {
      await open(tester, pianoRunWith(short: true));
      final short = pianoRunWith(
        short: true,
      ).mistakes.indexWhere((m) => m.kind == MistakeKind.shortHold);
      await next(tester, short);
      expect(find.text('F sharp too short'), findsOneWidget);
      expect(find.text('Written'), findsOneWidget);
      expect(find.text('Played'), findsOneWidget);
    });

    testWidgets('a waiting run counts slow notes, not mistakes', (
      tester,
    ) async {
      await open(tester, pianoRun(PianoRun.waiting));
      expect(find.textContaining('Slow note 1 of'), findsOneWidget);
      expect(find.textContaining('found in 0.8 s'), findsOneWidget);
    });

    testWidgets('a faultless run says so', (tester) async {
      await open(tester, pianoRun(PianoRun.perfect));
      expect(find.text('No mistakes'), findsOneWidget);
      expect(find.byTooltip('Next mistake'), findsNothing);
    });

    testWidgets('returns the measures to practise', (tester) async {
      await open(tester, pianoRun(PianoRun.passage));
      await tester.tap(find.text('Practise 12 and 13'));
      await tester.pumpAndSettle();
      expect(chosen, [const PracticePassage(11, 12)]);
    });

    testWidgets('going back chooses nothing', (tester) async {
      await open(tester, pianoRun(PianoRun.passage));
      await tester.tap(find.byTooltip('Back to the summary'));
      await tester.pumpAndSettle();
      expect(chosen, [null]);
    });

    for (final size in const [
      Size(740, 360),
      Size(956, 440),
      Size(1024, 768),
      Size(1440, 900),
    ]) {
      testWidgets('large text fits, whatever the mistake, at $size', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        for (final (review, kind) in [
          (pianoRun(PianoRun.passage), MistakeKind.missed),
          (pianoRunWith(wrongPitch: 76), MistakeKind.wrong),
          (pianoRun(PianoRun.passage), MistakeKind.late),
          (pianoRunWith(short: true), MistakeKind.shortHold),
          (pianoRun(PianoRun.waiting), null),
          (drumRun(DrumRun.passage), MistakeKind.early),
          (pianoRun(PianoRun.perfect), null),
        ]) {
          await tester.pumpWidget(const SizedBox());
          await open(tester, review, size: size);
          if (kind != null) {
            await next(
              tester,
              review.mistakes.indexWhere((m) => m.kind == kind),
            );
          }
          expect(tester.takeException(), isNull);
          // The words are whole inside their panel.
          if (review.mistakes.isNotEmpty) {
            final panel = tester.getRect(
              find.ancestor(
                of: find.byTooltip('Next mistake'),
                matching: find.byType(Panel),
              ),
            );
            final words = tester.getRect(
              find.textContaining(' of ${review.mistakes.length}'),
            );
            expect(panel.top <= words.top, isTrue);
          }
        }
      });
    }

    testWidgets('fits a phone', (tester) async {
      await open(
        tester,
        pianoRun(PianoRun.passage),
        size: const Size(740, 360),
      );
      expect(find.text('Mistake 1 of 16'), findsOneWidget);
      expect(find.text('Practise 12 and 13').hitTestable(), findsOneWidget);
    });
  });

  group('listening', () {
    testWidgets('my playing leaves the missed notes silent', (tester) async {
      await open(tester, pianoRun(PianoRun.passage));
      await play(tester, 1400);
      final pitches = audio.noteOns.map((e) => e.pitch).toSet();
      // Measure 12: the right hand was missed, the left one was played.
      expect(pitches, contains(59));
      expect(pitches, isNot(contains(79)));
      expect(find.byTooltip('Pause'), findsOneWidget);
      await tester.tap(find.byKey(const Key('review-play')));
      await tester.pump();
      expect(find.byTooltip('Play'), findsOneWidget);
    });

    testWidgets('the score plays every written note', (tester) async {
      await open(tester, pianoRun(PianoRun.passage));
      await tester.tap(find.text('The score'));
      await tester.pumpAndSettle();
      await play(tester, 1400);
      expect(audio.noteOns.map((e) => e.pitch), containsAll([79, 67, 59]));
      await tester.tap(find.byKey(const Key('review-play')));
      await tester.pump();
    });

    testWidgets('the mistakes follow the music', (tester) async {
      await open(tester, pianoRun(PianoRun.passage));
      await play(tester, 2600);
      expect(find.text('Mistake 1 of 16'), findsNothing);
      await tester.tap(find.byKey(const Key('review-play')));
      await tester.pump();
    });

    testWidgets('a measure without a mistake moves the mistake too', (
      tester,
    ) async {
      final review = pianoRun(PianoRun.passage);
      await open(tester, review);
      Future<void> toMeasure(int number) async {
        final bars = tester.getRect(find.byType(MeasureOverview));
        await tester.tapAt(
          Offset(
            bars.left + bars.width * (number - .5) / review.score.measureCount,
            bars.top + 20,
          ),
        );
        await tester.pumpAndSettle();
      }

      await next(tester, review.mistakes.length - 1);
      expect(find.text('Mistake 16 of 16'), findsOneWidget);
      // Before any mistake: the first one to come, and it stays while playing.
      await toMeasure(5);
      expect(excerpt(tester).slots, contains(4));
      expect(find.text('Mistake 1 of 16'), findsOneWidget);
      await play(tester, 600);
      expect(find.text('Mistake 1 of 16'), findsOneWidget);
      await tester.tap(find.byKey(const Key('review-play')));
      await tester.pumpAndSettle();
      // Past the passage: its last mistake.
      final past = review.mistakes.where((m) => m.measure < 16).length;
      await toMeasure(17);
      expect(find.text('Mistake $past of 16'), findsOneWidget);
    });

    testWidgets('stops by itself at the end of the piece', (tester) async {
      final review = pianoRun(PianoRun.passage);
      await open(tester, review);
      await next(tester, review.mistakes.length - 1);
      // From measure 28 to the end.
      await play(tester, 5 * 1500 + 200);
      expect(find.byTooltip('Play'), findsOneWidget);
    });

    testWidgets('a kit sounds through the drum channel only', (tester) async {
      await open(tester, drumRun(DrumRun.passage));
      await play(tester, 2000);
      expect(audio.drumOns, isNotEmpty);
      expect(audio.noteOns, isEmpty);
      await tester.tap(find.byKey(const Key('review-play')));
      await tester.pump();
    });
  });

  test('a drum stroke is never too short: it has no length', () {
    final kinds = {for (final m in drumRun(DrumRun.passage).mistakes) m.kind};
    expect(kinds, isNot(contains(MistakeKind.shortHold)));
    expect(kinds, contains(MistakeKind.wrong));
    final SessionResult result = drumRun(DrumRun.perfect).result;
    expect(
      result.notes.map((NoteJudgment j) => j.sustainRatio),
      everyElement(isNull),
    );
  });
}
