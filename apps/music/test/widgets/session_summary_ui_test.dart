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
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:music/painters/excerpt_painter.dart';
import 'package:music/services/audio_service.dart';
import 'package:music/services/leaderboard_service.dart';
import 'package:music/state/leaderboard.dart';
import 'package:music/state/performance_scoring_core.dart';
import 'package:music/state/play_reward_cue.dart';
import 'package:music/state/post_play_rating_notifier.dart';
import 'package:music/state/run_review.dart';
import 'package:music/state/session_summary.dart';
import 'package:music/widgets/mistake_replay.dart';
import 'package:music/components/swap_window.dart';
import 'package:music/state/practice_places.dart';
import 'package:music/widgets/run_step_view.dart';
import 'package:music/widgets/session_summary_modal.dart';

import '../support/localized.dart';
import '../support/run_fixtures.dart';
import '../support/step_fixtures.dart';
import 'session_summary_ui_test.mocks.dart';

const _phone = Size(956, 440);
const _desktop = Size(1440, 900);

/// A run on the first notes of the fixture piece, in the hands and at the
/// speed asked for.
RunReview _short({String hands = 'both', double speed = 1, bool wait = false}) {
  final score = pianoRun(PianoRun.passage).score;
  return RunReview.of(
    score,
    SessionResult.fromJudgments(
      pieceId: 'p',
      title: 'Etude',
      hands: hands,
      judgments: [
        NoteJudgment(
          noteIndex: 0,
          pitch: score.notes.first.pitch,
          startMs: 0,
          waitMode: wait,
          verdict: TimingVerdict.perfect,
          timingOffsetMs: wait ? null : 0,
          reactionMs: wait ? 50 : null,
          sustainRatio: 1,
        ),
      ],
      bestCombo: 1,
      playedAtMs: 0,
      speed: speed,
    ),
  );
}

@GenerateNiceMocks([MockSpec<LeaderboardService>(), MockSpec<AudioService>()])
void main() {
  late List<SummaryOutcome> outcomes;

  Future<ProviderContainer> open(
    WidgetTester tester,
    RunReview run, {
    Size size = _desktop,
    RunCount? count,
    SummaryStep? step,
    int? rank,
    void Function(ProviderContainer container)? before,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final boards = MockLeaderboardService();
    when(
      boards.getLeaderboard(
        scoreId: anyNamed('scoreId'),
        mode: anyNamed('mode'),
      ),
    ).thenAnswer(
      (_) async => rank == null
          ? Leaderboard.empty
          : Leaderboard(
              entries: const [],
              total: 48,
              own: LeaderboardEntry(
                rank: rank,
                userId: 'me',
                handle: null,
                displayName: null,
                subscore: 91,
                tiebreakMetric: 0,
                achievedAtMs: 0,
              ),
            ),
    );
    final container = ProviderContainer(
      overrides: [
        leaderboardServiceProvider.overrideWithValue(boards),
        audioServiceProvider.overrideWithValue(MockAudioService()),
        postPlayRatingEligibleProvider.overrideWithValue(false),
      ],
    );
    addTearDown(container.dispose);
    before?.call(container);
    outcomes = [];
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: localizedApp(
          Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async => outcomes.add(
                  await showSessionSummary(
                    context,
                    run.result,
                    score: run.score,
                    count: count,
                    step: step,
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
    return container;
  }

  ExcerptPainter excerpt(WidgetTester tester) => tester
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .map((paint) => paint.painter)
      .whereType<ExcerptPainter>()
      .single;

  group('the score', () {
    testWidgets('is there with what it is made of, without the best combo', (
      tester,
    ) async {
      await open(tester, pianoRun(PianoRun.passage), rank: 12);
      expect(find.text('91%'), findsOneWidget);
      expect(find.text('Mastered'), findsOneWidget);
      for (final text in ['Timing', 'Correct notes', 'Sustain']) {
        expect(find.text(text), findsOneWidget);
      }
      expect(find.textContaining('late on average'), findsOneWidget);
      expect(find.text('#12 of 48'), findsOneWidget);
      expect(find.textContaining('combo'), findsNothing);
      expect(find.textContaining('×'), findsNothing);
    });

    testWidgets('of a run with both modes is given for each', (tester) async {
      await open(tester, pianoRun(PianoRun.twoScores));
      expect(find.text('Without Wait for me'), findsOneWidget);
      expect(find.text('With Wait for me'), findsOneWidget);
      expect(find.text('m. 1 to 16'), findsOneWidget);
      expect(find.text('m. 17 to 32'), findsOneWidget);
      expect(find.text('Mastered'), findsNothing);
    });

    for (final (name, hands, speed, wait, text) in [
      ('one hand', 'right', 1.0, false, 'To master it: 90% with both hands'),
      ('slowed down', 'both', .8, false, 'To master it: 90% at normal speed'),
      ('waiting', 'both', 1.0, true, 'To master it: 90% without Wait for me'),
      // One reason at a time, the speed first.
      ('slow, one hand', 'left', .8, true, 'To master it: 90% at normal speed'),
    ]) {
      testWidgets('a high score says why it is not mastery: $name', (
        tester,
      ) async {
        await open(tester, _short(hands: hands, speed: speed, wait: wait));
        expect(find.text('Mastered'), findsNothing);
        expect(find.text(text), findsOneWidget);
      });
    }

    testWidgets('with part of the kit muted, a run masters nothing', (
      tester,
    ) async {
      final run = drumRun(DrumRun.perfect);
      await open(
        tester,
        run,
        count: RunCount.of(
          run.result,
          twoHands: false,
          muted: {'kitPieceCrash'},
        ),
      );
      expect(find.text('Mastered'), findsNothing);
      expect(find.text('To master it: 90% with the whole kit'), findsOneWidget);
    });
  });

  group('the points cue', () {
    testWidgets('shows what the run earned', (tester) async {
      await open(
        tester,
        _short(),
        before: (c) {
          c.read(playRewardCueProvider.notifier)
            ..arm('s1')
            ..report('s1', 12);
        },
      );
      expect(find.byKey(const Key('summary-points-cue')), findsOneWidget);
      expect(find.text('+12 points'), findsOneWidget);
    });

    testWidgets('stays away without points, and comes with a late answer', (
      tester,
    ) async {
      final container = await open(
        tester,
        _short(),
        before: (c) => c.read(playRewardCueProvider.notifier).arm('s1'),
      );
      expect(find.byKey(const Key('summary-points-cue')), findsNothing);
      container.read(playRewardCueProvider.notifier).report('s1', 5);
      await tester.pumpAndSettle();
      expect(find.text('+5 points'), findsOneWidget);
    });
  });

  group('the passage', () {
    testWidgets('is proposed, drawn, and can be practised at once', (
      tester,
    ) async {
      await open(tester, pianoRun(PianoRun.passage));
      expect(find.text('To practise: measures 12 and 13'), findsOneWidget);
      expect(excerpt(tester).slots, [11, 12]);
      await tester.tap(find.byKey(const Key('summary-practise')));
      await tester.pumpAndSettle();
      expect(outcomes, [
        (
          action: SummaryAction.practise,
          passage: const PracticePassage(11, 12),
        ),
      ]);
    });

    testWidgets('gives way to another measure, then comes back', (
      tester,
    ) async {
      await open(tester, pianoRun(PianoRun.passage));
      await tester.tap(find.textContaining('Measure 21'));
      await tester.pumpAndSettle();
      expect(find.text('To practise: measure 21'), findsOneWidget);
      expect(excerpt(tester).slots, contains(20));
      await tester.tap(find.textContaining('Measures 12 and 13'));
      await tester.pumpAndSettle();
      expect(find.text('To practise: measures 12 and 13'), findsOneWidget);
      await tester.tap(find.textContaining('Measure 28'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('summary-practise')));
      await tester.pumpAndSettle();
      expect(outcomes.single.passage, const PracticePassage(27, 27));
    });

    testWidgets('is not proposed for one or two notes', (tester) async {
      await open(tester, pianoRun(PianoRun.few));
      expect(find.text('Nothing to practise'), findsOneWidget);
      expect(
        find.text('2 small mistakes over 204 notes: one missed and one late.'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('summary-practise')), findsNothing);
      await tester.tap(find.byKey(const Key('summary-retry')));
      await tester.pumpAndSettle();
      expect(outcomes, [(action: SummaryAction.retry, passage: null)]);
    });

    testWidgets('leaves nothing to say after a faultless run', (tester) async {
      await open(tester, pianoRun(PianoRun.perfect));
      expect(find.text('No mistakes'), findsOneWidget);
      expect(find.byKey(const Key('summary-practise')), findsNothing);
    });

    testWidgets('a slow run is played again at full speed', (tester) async {
      await open(tester, pianoRun(PianoRun.slow));
      await tester.tap(find.text('Play again at 100%'));
      await tester.pumpAndSettle();
      expect(outcomes.single.action, SummaryAction.retryAtFullSpeed);
    });

    testWidgets('chosen in the review goes straight to practice', (
      tester,
    ) async {
      await open(tester, pianoRun(PianoRun.passage));
      await tester.tap(find.text('Hear my playing'));
      await tester.pumpAndSettle();
      expect(find.byType(MistakeReviewPage), findsOneWidget);
      await tester.tap(find.text('Practise 12 and 13'));
      await tester.pumpAndSettle();
      expect(outcomes.single, (
        action: SummaryAction.practise,
        passage: const PracticePassage(11, 12),
      ));
    });

    testWidgets('leaving the review comes back to the score', (tester) async {
      await open(tester, pianoRun(PianoRun.passage));
      await tester.tap(find.text('Hear my playing'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Back to the summary'));
      await tester.pumpAndSettle();
      expect(find.byType(SessionSummaryPage), findsOneWidget);
      expect(outcomes, isEmpty);
    });
  });

  group('leaving', () {
    testWidgets('only the cross does it, not the back gesture', (tester) async {
      await open(tester, _short());
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(outcomes, isEmpty);
      await tester.tap(find.byTooltip('Close the summary'));
      await tester.pumpAndSettle();
      expect(outcomes, [(action: SummaryAction.close, passage: null)]);
      expect(find.byType(SessionSummaryPage), findsNothing);
    });

    for (final size in const [
      _phone,
      Size(568, 320),
      Size(844, 390),
      Size(700, 900),
      Size(1024, 768),
    ]) {
      testWidgets('every action is in reach at $size', (tester) async {
        await open(tester, pianoRun(PianoRun.twoScores), size: size);
        for (final target in [
          find.byTooltip('Close the summary'),
          find.byKey(const Key('summary-retry')),
          find.byKey(const Key('summary-practise')),
        ]) {
          expect(target.hitTestable(), findsOneWidget);
        }
      });
    }

    for (final size in const [
      _phone,
      Size(844, 390),
      Size(700, 900),
      Size(1376, 1032),
      _desktop,
    ]) {
      testWidgets('large text does not overflow at $size', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        for (final run in [
          pianoRun(PianoRun.passage),
          pianoRun(PianoRun.twoScores),
          drumRun(DrumRun.passage),
        ]) {
          await tester.pumpWidget(const SizedBox());
          await open(tester, run, size: size);
          expect(tester.takeException(), isNull);
          final listen = size.shortestSide < 500
              ? find.byTooltip('Hear my playing')
              : find.text('Hear my playing');
          // In a narrow window the card is under the score.
          if (listen.evaluate().isEmpty) {
            await tester.drag(find.byType(ListView), const Offset(0, -900));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }
          await tester.tap(listen);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      });
    }
  });

  group('what the run changed', () {
    Future<StepSample> openStep(
      WidgetTester tester,
      StepRun kind, {
      Size size = _desktop,
    }) async {
      final sample = stepRun(kind);
      await open(
        tester,
        sample.run,
        size: size,
        count: sample.step.step.run,
        step: sample.step,
      );
      return sample;
    }

    for (final (kind, title, text, main, action) in [
      (
        StepRun.placeFreed,
        'A spot is free!',
        'You passed 60%: you can choose another piece, and replay this one '
            'whenever you like.',
        'Choose a piece',
        SummaryAction.choosePiece,
      ),
      (
        StepRun.mastered,
        'Mastered!',
        'Over 90% at normal speed. This piece is yours, replay it whenever '
            'you like.',
        'Back to my pieces',
        SummaryAction.myPieces,
      ),
      (
        StepRun.oneHand,
        'The left hand is missing',
        'Your 85% is kept. Play with both hands and reach 60% to free the '
            'spot.',
        'Play with both hands',
        SummaryAction.playWhole,
      ),
      (
        StepRun.noKick,
        'The kick is missing',
        'Your 85% is kept. Play with the whole kit and reach 60% to free the '
            'spot.',
        'Play the whole kit',
        SummaryAction.playWhole,
      ),
    ]) {
      testWidgets('is said first, with what to do next: $kind', (tester) async {
        await openStep(tester, kind);
        expect(find.text(title), findsOneWidget);
        expect(find.text(text), findsOneWidget);
        expect(find.text(main), findsOneWidget);
        await tester.tap(find.byKey(const Key('step-main')));
        await tester.pumpAndSettle();
        expect(outcomes, [(action: action, passage: null)]);
      });
    }

    testWidgets('gives way to the detail of the run', (tester) async {
      await openStep(tester, StepRun.placeFreed);
      await tester.tap(find.text('See the notes to redo'));
      await tester.pumpAndSettle();
      expect(find.text('A spot is free!'), findsNothing);
      expect(find.text('Hear my playing'), findsOneWidget);
    });

    testWidgets('a record is told with the former score', (tester) async {
      await openStep(tester, StepRun.placeFreed);
      expect(find.text('64%'), findsOneWidget);
      expect(find.text('New best'), findsOneWidget);
      expect(find.text('You were at 52%'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Your best score goes from 52% to 64%'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('step-replay')));
      await tester.pumpAndSettle();
      expect(outcomes.single.action, SummaryAction.retry);
    });

    testWidgets('one hand keeps its score, beside that of both', (
      tester,
    ) async {
      await openStep(tester, StepRun.oneHand);
      expect(find.text('85%'), findsOneWidget);
      expect(find.text('With the right hand'), findsOneWidget);
      expect(find.text('New best'), findsNothing);
      await tester.tap(find.byKey(const Key('step-scores')));
      await tester.pumpAndSettle();
      expect(outcomes.single.action, SummaryAction.myScores);
    });

    testWidgets('the piece can be swapped, or kept', (tester) async {
      await openStep(tester, StepRun.oneHand);
      await tester.tap(find.byKey(const Key('step-swap')));
      await tester.pumpAndSettle();
      expect(find.byType(SwapWindow), findsOneWidget);
      await tester.tap(find.text('Keep Arabesque n° 1'));
      await tester.pumpAndSettle();
      expect(outcomes, isEmpty);
      await tester.tap(find.byKey(const Key('step-swap')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('See the whole catalogue'));
      await tester.pumpAndSettle();
      expect(outcomes.single.action, SummaryAction.choosePiece);
    });

    for (final size in const [
      _phone,
      Size(568, 320),
      Size(844, 390),
      Size(700, 900),
      Size(1024, 768),
    ]) {
      testWidgets('fits at $size, with large texts too', (tester) async {
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        for (final scale in [1.0, 1.5]) {
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          for (final kind in StepRun.values) {
            await tester.pumpWidget(const SizedBox());
            await openStep(tester, kind, size: size);
            expect(tester.takeException(), isNull);
            for (final key in ['step-review', 'step-main']) {
              expect(find.byKey(Key(key)).hitTestable(), findsOneWidget);
            }
          }
        }
      });
    }
  });
}
