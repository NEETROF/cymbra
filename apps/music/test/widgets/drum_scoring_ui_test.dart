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
import 'package:music/state/app_area.dart';
import 'package:music/state/practice_places.dart';
import 'package:music/state/recent_pieces.dart';
import 'package:music/widgets/played_piece_listener.dart';
import 'package:music/painters/drum_cascade_painter.dart';
import 'package:music/painters/hit_effects_painter.dart';
import 'package:music/painters/staff_painter.dart';
import 'package:music/screens/player_screen.dart';
import 'package:music/services/audio_service.dart';
import 'package:music/services/connectivity_service.dart';
import 'package:music/services/leaderboard_service.dart';
import 'package:music/services/midi_service.dart';
import 'package:music/services/notation_engine.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/services/score_asset_source.dart';
import 'package:music/state/leaderboard.dart';
import 'package:music/state/drum_kit.dart';
import 'package:music/state/performance_scoring.dart';
import 'package:music/state/play_sync_notifier.dart';
import 'package:music/state/performance_scoring_core.dart';
import 'package:music/state/player_notifier.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/state/session_summary.dart';
import 'package:music/widgets/live_score.dart';
import 'package:music/widgets/session_summary_modal.dart';

import '../support/fakes.dart';
import '../support/localized.dart';
import '../support/music_data_fakes.dart';
import '../support/notation_fakes.dart';
import '../support/prefs_fakes.dart';
import '../support/run_fixtures.dart';

// The gauge, the summary and the replay over a percussion run (change:
// add-drum-scoring).

const _entry = CatalogEntry(
  id: 'drums-ui',
  title: 'Groove ouvert',
  composer: 'Cymbra',
  assetPath: 'assets/scores/groove.musicxml',
  level: PracticeLevel.beginner,
);

class _EmptyLeaderboardService implements LeaderboardService {
  @override
  Future<Leaderboard> getLeaderboard({
    required String scoreId,
    required LeaderboardMode mode,
    int offset = 0,
    int limit = 50,
  }) async => Leaderboard.empty;

  @override
  Future<Map<String, LeaderboardStanding>> getMyStandings(
    List<String> scoreIds,
  ) async => const {};
}

Future<void> _frames(WidgetTester tester, {int count = 1}) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<ProviderContainer> _pumpPlayer(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(1400, 900));
  final container = ProviderContainer(
    overrides: [
      connectivityServiceProvider.overrideWithValue(const SteadyNetwork()),
      scoreCatalogProvider.overrideWithValue(const [_entry]),
      scoreAssetSourceProvider.overrideWithValue(FakeScoreAssetSource()),
      notationEngineProvider.overrideWithValue(
        FakeNotationEngine(document: sampleOpenGrooveDocument()),
      ),
      midiServiceProvider.overrideWithValue(FakeMidiService()),
      scoreSourceProvider.overrideWithValue(FakeScoreSource()),
      audioServiceProvider.overrideWithValue(RecordingAudioService()),
      preferencesServiceProvider.overrideWithValue(FakePreferencesService()),
    ],
  );
  container.read(selectedScoreProvider.notifier).select(_entry);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: localizedApp(const PlayerScreen()),
    ),
  );
  await _frames(tester, count: 12);
  final validate = find.byKey(const Key('play-settings-done'));
  if (validate.evaluate().isNotEmpty) {
    await tester.tap(validate);
    await _frames(tester, count: 6);
  }
  return container;
}

/// Records which submission path a finished run took (change:
/// add-practice-focus-controls, design D7), so the decision is asserted on the
/// **seam** rather than on the absence of something in the UI.
///
/// A hand double rather than a mockito mock: `PlaySyncNotifier` is a Riverpod
/// notifier, so the override has to construct the generated base class — one of
/// the documented exceptions in the `flutter-testing` skill.
class _RecordingPlaySync extends PlaySyncNotifier {
  _RecordingPlaySync(this._calls);

  /// The test's own sink. Held privately: a notifier exposes its API through
  /// `state`, and a public field here trips `avoid_public_notifier_properties`.
  final List<String> _calls;

  @override
  int build() => 0;

  @override
  Future<void> captureSession(SessionResult result, {RunCount? run}) async {
    _calls.add(run?.id == result.runId ? 'session' : 'another run');
  }

  @override
  Future<void> capturePractice({String? scoreId, RunCount? run}) async {
    _calls.add(run?.part == null ? 'passage' : 'practice');
  }
}

Future<({ProviderContainer container, List<String> calls})> _pumpPlayerWithSync(
  WidgetTester tester, {
  List<Override> overrides = const [],
}) async {
  await tester.binding.setSurfaceSize(const Size(1400, 900));
  final calls = <String>[];
  final container = ProviderContainer(
    overrides: [
      connectivityServiceProvider.overrideWithValue(const SteadyNetwork()),
      scoreCatalogProvider.overrideWithValue(const [_entry]),
      scoreAssetSourceProvider.overrideWithValue(FakeScoreAssetSource()),
      notationEngineProvider.overrideWithValue(
        FakeNotationEngine(document: sampleOpenGrooveDocument()),
      ),
      midiServiceProvider.overrideWithValue(FakeMidiService()),
      scoreSourceProvider.overrideWithValue(FakeScoreSource()),
      audioServiceProvider.overrideWithValue(RecordingAudioService()),
      preferencesServiceProvider.overrideWithValue(FakePreferencesService()),
      playSyncNotifierProvider.overrideWith(() => _RecordingPlaySync(calls)),
      ...overrides,
    ],
  );
  container.read(selectedScoreProvider.notifier).select(_entry);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: localizedApp(const PlayedPieceListener(child: PlayerScreen())),
    ),
  );
  await _frames(tester, count: 12);
  final validate = find.byKey(const Key('play-settings-done'));
  if (validate.evaluate().isNotEmpty) {
    await tester.tap(validate);
    await _frames(tester, count: 6);
  }
  return (container: container, calls: calls);
}

/// Runs the loaded percussion score from the top to past its end, free-run, so
/// the scorer finalises and the screen routes the result.
Future<void> _runToEnd(WidgetTester tester, ProviderContainer c) async {
  final player = c.read(playerProvider.notifier);
  if (c.read(playerProvider).waitMode) player.toggleWaitMode();
  player.setPlaying(true);
  await _frames(tester, count: 4);
  player.advance(c.read(playerProvider).scoredRunEndMs + 1000);
  await _frames(tester, count: 8);
}

Future<void> _teardown(WidgetTester tester, ProviderContainer container) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump();
  container.dispose();
}

// --- summary / replay fixtures ------------------------------------------

NoteJudgment _stroke(
  int i,
  TimingVerdict v, {
  int pitch = 38,
  bool wrong = false,
  int startMs = 0,
}) => NoteJudgment(
  noteIndex: wrong ? -1 : i,
  pitch: pitch,
  startMs: startMs,
  waitMode: false,
  verdict: v,
  timingOffsetMs: wrong ? null : 0,
  sustainRatio: null, // percussion: absent, never zero
  wrong: wrong,
);

SessionResult _drumResult() => SessionResult.fromJudgments(
  pieceId: 'drums-ui',
  title: 'Groove ouvert',
  hands: 'both',
  judgments: [
    _stroke(0, TimingVerdict.perfect, pitch: 42),
    _stroke(1, TimingVerdict.late, pitch: 38, startMs: 600),
    _stroke(2, TimingVerdict.missed, pitch: 36, startMs: 1200),
    _stroke(3, TimingVerdict.perfect, pitch: 47, wrong: true, startMs: 900),
  ],
  bestCombo: 1,
  playedAtMs: 0,
  speed: 1,
  percussion: true,
);

SessionResult _keyboardResult() => SessionResult.fromJudgments(
  pieceId: 'p',
  title: 'Sonata',
  hands: 'both',
  judgments: [
    const NoteJudgment(
      noteIndex: 0,
      pitch: 60,
      startMs: 0,
      waitMode: false,
      verdict: TimingVerdict.perfect,
      timingOffsetMs: 0,
      sustainRatio: 1,
    ),
  ],
  bestCombo: 1,
  playedAtMs: 0,
  speed: 1,
);

Widget _scoped(Widget home) => UncontrolledProviderScope(
  container: ProviderContainer(
    overrides: [
      leaderboardServiceProvider.overrideWithValue(_EmptyLeaderboardService()),
      audioServiceProvider.overrideWithValue(RecordingAudioService()),
    ],
  ),
  child: localizedApp(home),
);

Future<void> _openSummary(WidgetTester tester, SessionResult r) async {
  await tester.pumpWidget(
    _scoped(
      Scaffold(
        body: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () => showSessionSummary(
              context,
              r,
              score: drumRun(DrumRun.few).score,
            ),
            child: const Text('go'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('go'));
  await tester.pumpAndSettle();
}

void main() {
  group('one score, and nothing else over the notes', () {
    testWidgets('hidden before a run, shown in the cascade during one', (
      tester,
    ) async {
      final c = await _pumpPlayer(tester);
      expect(find.byType(LiveScore), findsNothing);

      c.read(playerProvider.notifier)
        ..toggleWaitMode()
        ..setPlaying(true);
      await _frames(tester, count: 3);
      expect(c.read(performanceScorerProvider).active, isTrue);
      expect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is DrumCascadePainter,
        ),
        findsOneWidget,
      );
      expect(tester.getSize(find.byType(LiveScore)).height, greaterThan(0));
      expect(
        find.descendant(
          of: find.byType(LiveScore),
          matching: find.text('100%'),
        ),
        findsOneWidget,
      );
      await _teardown(tester, c);
    });

    testWidgets('shown in a percussion notation mode too', (tester) async {
      final c = await _pumpPlayer(tester);
      c.read(playerProvider.notifier)
        ..toggleWaitMode()
        ..setPlaying(true);
      await _frames(tester, count: 3);
      await tester.tap(find.text('Staff'));
      await _frames(tester, count: 3);
      expect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is StaffPainter,
        ),
        findsWidgets,
      );
      expect(tester.getSize(find.byType(LiveScore)).height, greaterThan(0));
      await _teardown(tester, c);
    });

    testWidgets('nothing floats over the play surface: the feedback is IN it', (
      tester,
    ) async {
      final c = await _pumpPlayer(tester);
      c.read(playerProvider.notifier)
        ..toggleWaitMode()
        ..setPlaying(true);
      await _frames(tester, count: 3);
      // A percussion run carries no spark layer at all: the surface lights the
      // note the stroke answered and flashes the piece that was struck, both
      // inside the painter that drew them. The separate layer that used to
      // float over the lanes anchored its sparks to the bottom of the screen —
      // under the drawn kit, where nothing happens — and the keyboard's own
      // layer has never applied here.
      expect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is HitEffectsPainter,
        ),
        findsNothing,
      );
      await _teardown(tester, c);
    });

    testWidgets(
      'a percussion notation mode draws no keyboard-anchored sparks',
      (tester) async {
        final c = await _pumpPlayer(tester);
        c.read(playerProvider.notifier)
          ..toggleWaitMode()
          ..setPlaying(true);
        await _frames(tester, count: 3);
        await tester.tap(find.text('Staff'));
        await _frames(tester, count: 3);
        // The staff shows the pad strip, not a keyboard: piano-keyed sparks
        // would land on coordinates that mean nothing here.
        expect(
          find.byWidgetPredicate(
            (w) => w is CustomPaint && w.painter is HitEffectsPainter,
          ),
          findsNothing,
        );
        await _teardown(tester, c);
      },
    );

    testWidgets(
      'the combo climbs on landed strokes and resets on a wrong one',
      (tester) async {
        final c = await _pumpPlayer(tester);
        final player = c.read(playerProvider.notifier)
          ..toggleWaitMode()
          ..setPlaying(true);
        await _frames(tester, count: 3);
        player
          ..noteOn(42)
          ..noteOn(49)
          ..noteOn(36);
        await _frames(tester, count: 2);
        expect(c.read(performanceScorerProvider).combo, 3);
        expect(c.read(performanceScorerProvider).recentHits, hasLength(3));

        player.noteOn(47); // a tom nobody asked for
        await _frames(tester, count: 2);
        expect(c.read(performanceScorerProvider).combo, 0);
        expect(c.read(performanceScorerProvider).bestCombo, 3);
        await _teardown(tester, c);
      },
    );
  });

  group('the percussion summary shows two dimensions', () {
    testWidgets('no sustain row — absent, not an empty bar', (tester) async {
      await _openSummary(tester, _drumResult());
      expect(find.text('Timing'), findsOneWidget);
      expect(find.text('Correct strokes'), findsOneWidget);
      expect(find.text('Sustain'), findsNothing);
      expect(find.textContaining('Drums'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
    });

    testWidgets('a keyboard summary keeps its three dimensions', (
      tester,
    ) async {
      await _openSummary(tester, _keyboardResult());
      expect(find.text('Timing'), findsOneWidget);
      expect(find.text('Sustain'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
    });
  });

  group('a focus-restricted run is scored but not submitted (design D7)', () {
    testWidgets('a full-kit run is submitted as a session', (tester) async {
      final r = await _pumpPlayerWithSync(tester);
      expect(r.container.read(playerProvider).isFocusRestrictedRun, isFalse);
      await _runToEnd(tester, r.container);
      expect(r.calls, ['session']);
      await _teardown(tester, r.container);
    });

    testWidgets('a run with a piece muted is captured as practice instead', (
      tester,
    ) async {
      final r = await _pumpPlayerWithSync(tester);
      r.container.read(playerProvider.notifier).muteDrumPiece(kKickPieceId);
      expect(r.container.read(playerProvider).isFocusRestrictedRun, isTrue);
      await _runToEnd(tester, r.container);
      // Never ranked — a clean groove with a piece muted is not the same
      // achievement, and the boards carry the same piece id either way…
      expect(r.calls, isNot(contains('session')));
      // …but it still holds the streak: an isolation drill is practice.
      expect(r.calls, ['practice']);
      await _teardown(tester, r.container);
    });
  });

  group('after the summary, the player', () {
    Future<ProviderContainer> finish(WidgetTester tester) async {
      final r = await _pumpPlayerWithSync(tester);
      await _runToEnd(tester, r.container);
      // Nothing was played: every stroke was missed.
      expect(find.byType(SessionSummaryPage), findsOneWidget);
      return r.container;
    }

    testWidgets('practises the passage from its first note', (tester) async {
      final c = await finish(tester);
      await tester.tap(find.byKey(const Key('summary-practise')));
      await _frames(tester, count: 12);
      expect(find.byType(SessionSummaryPage), findsNothing);
      expect(c.read(playerProvider).practiceStartMeasure, 0);
      expect(c.read(playerProvider).armed, isTrue);
      expect(c.read(performanceScorerProvider).lastResult, isNull);
      await _teardown(tester, c);
    });

    testWidgets('plays it all again from the top', (tester) async {
      final c = await finish(tester);
      await tester.tap(find.byKey(const Key('summary-retry')));
      await _frames(tester, count: 12);
      expect(find.byType(SessionSummaryPage), findsNothing);
      expect(c.read(playerProvider).practiceStartMeasure, isNull);
      expect(c.read(playerProvider).elapsedMs, lessThan(1000));
      await _teardown(tester, c);
    });
  });

  group('a run that changes something for its piece', () {
    Future<ProviderContainer> finish(
      WidgetTester tester, {
      required bool withoutKick,
    }) async {
      final r = await _pumpPlayerWithSync(
        tester,
        // Nothing is played here: a step at 0 is reached all the same.
        overrides: [
          practiceStepsProvider.overrideWithValue((free: 0, mastered: 90)),
        ],
      );
      final c = r.container;
      if (withoutKick) {
        c.read(playerProvider.notifier).muteDrumPiece(kKickPieceId);
      }
      await _runToEnd(tester, c);
      return c;
    }

    testWidgets('says that its place is free, then leads to the catalogue', (
      tester,
    ) async {
      final c = await finish(tester, withoutKick: false);
      expect(find.text('A spot is free!'), findsOneWidget);
      expect(c.read(recentPiecesProvider).value!.single.holdsPlace, isFalse);
      await tester.tap(find.byKey(const Key('step-main')));
      await _frames(tester, count: 12);
      expect(c.read(nextAfterPieceProvider), AfterPiece.catalogue);
      await _teardown(tester, c);
    });

    testWidgets('names the kit piece left out, then plays them all', (
      tester,
    ) async {
      final c = await finish(tester, withoutKick: true);
      expect(find.text('The kick is missing'), findsOneWidget);
      expect(c.read(recentPiecesProvider).value!.single.holdsPlace, isTrue);
      await tester.tap(find.byKey(const Key('step-main')));
      await _frames(tester, count: 12);
      expect(find.byType(SessionSummaryPage), findsNothing);
      expect(c.read(playerProvider).mutedDrumPieces, isEmpty);
      expect(c.read(playerProvider).elapsedMs, lessThan(1000));
      await _teardown(tester, c);
    });
  });
}
