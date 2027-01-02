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

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/widgets/session_summary_modal.dart';
import 'package:music/state/session_summary_store.dart';
import 'package:music/state/lesson_context.dart';
import 'package:music/components/setting_controls.dart';
import 'package:music/state/performance_scoring.dart';
import 'package:music/state/player_data.dart';
import 'package:music/courses/course_manifest.dart';
import 'package:music/screens/lesson_player_screen.dart';
import 'package:music/screens/player_screen.dart';
import 'package:music/services/audio_service.dart';
import 'package:music/services/course_catalog_service.dart';
import 'package:music/services/midi_service.dart';
import 'package:music/services/notation_engine.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/services/score_asset_source.dart';
import 'package:music/state/course_completion_notifier.dart';
import 'package:music/state/player_notifier.dart';
import 'package:music/state/session_summary.dart';
import 'package:music/state/performance_scoring_core.dart';

import '../support/fakes.dart';
import '../support/localized.dart';
import '../support/notation_fakes.dart';
import '../support/prefs_fakes.dart';
import '../support/run_ender.dart';
import 'package:music/state/session_notifier.dart';
import '../support/session_fakes.dart';

class _FakeService implements CourseCatalogService {
  _FakeService(this.manifest);
  final String manifest;
  @override
  Future<List<CourseListing>> listCourses() async => const [];
  @override
  Future<String?> getCourseManifestJson(String id) async => manifest;
}

/// A lesson with one piece step on the bundled Ode to Joy, right hand, goal 60 %.
String _manifest({String bundled = 'ode-to-joy'}) =>
    '''
{
  "schemaVersion": 2, "id": "c1",
  "title": {"en": "Fa et sol"},
  "blocks": [
    {"type": "text", "text": {"en": "Your turn."}},
    {"type": "piece", "score": {"bundled": "$bundled"}, "hands": "right",
     "speed": 0.5, "waitMode": true, "passPct": 60,
     "title": {"en": "Ode — right hand"}},
    {"type": "text", "text": {"en": "Well done."}}
  ]
}
''';

/// A lesson chaining two piece steps on the same tune (steps 1 and 3).
const String _chain = '''
{
  "schemaVersion": 2, "id": "c1",
  "title": {"en": "Fa et sol"},
  "blocks": [
    {"type": "text", "text": {"en": "Your turn."}},
    {"type": "piece", "score": {"bundled": "ode-to-joy"}, "hands": "right",
     "speed": 0.5, "waitMode": true, "passPct": 60,
     "title": {"en": "Ode — slowly"}},
    {"type": "text", "text": {"en": "Now in rhythm."}},
    {"type": "piece", "score": {"bundled": "ode-to-joy"}, "hands": "right",
     "speed": 1.0, "waitMode": false, "passPct": 60,
     "title": {"en": "Ode — in rhythm"}},
    {"type": "text", "text": {"en": "Well done."}}
  ]
}
''';

Future<ProviderContainer> _pump(
  WidgetTester tester, {
  String? bundled,
  String? manifest,
  FakePreferencesService? prefs,
}) async {
  final midi = FakeMidiService();
  addTearDown(midi.close);
  final container = ProviderContainer(
    overrides: [
      sessionNotifierProvider.overrideWith(FixedSession.new),
      performanceScorerProvider.overrideWith(RunEnder.new),
      courseCatalogServiceProvider.overrideWithValue(
        _FakeService(manifest ?? _manifest(bundled: bundled ?? 'ode-to-joy')),
      ),
      preferencesServiceProvider.overrideWithValue(
        prefs ?? FakePreferencesService(),
      ),
      audioServiceProvider.overrideWithValue(RecordingAudioService()),
      midiServiceProvider.overrideWithValue(midi),
      scoreAssetSourceProvider.overrideWithValue(FakeScoreAssetSource()),
      notationEngineProvider.overrideWithValue(FakeNotationEngine()),
      scoreSourceProvider.overrideWithValue(FakeScoreSource()),
    ],
  );
  addTearDown(container.dispose);
  await tester.binding.setSurfaceSize(const Size(1400, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: localizedApp(
        const LessonPlayerScreen(courseId: 'c1'),
        locale: const Locale('en'),
      ),
    ),
  );
  await tester.pumpAndSettle();
  // Past the hook, onto the piece step.
  await tester.tap(find.byKey(const Key('lesson-next')));
  await tester.pumpAndSettle();
  return container;
}

/// Unmounts the tree before the container is disposed, so the player's and the
/// setup modal's timers are cancelled before the test ends.
Future<void> _teardown(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

/// Bounded frames: the player runs a Ticker, so pumpAndSettle never settles.
Future<void> _frames(WidgetTester tester, [int n = 12]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

SessionResult _result(double pct) => SessionResult(
  pieceId: 'ode-to-joy',
  title: 'Ode to Joy',
  hands: 'right',
  overallSyncPct: pct,
  runMode: RunMode.wait,
  freeSyncPct: null,
  waitSyncPct: pct,
  freeOnsetCount: 0,
  waitOnsetCount: 10,
  avgFreeOffsetMs: null,
  avgReactionMs: 100,
  timing: pct,
  correctness: pct,
  sustain: null,
  verdictCounts: const {},
  wrongNotes: 0,
  bestCombo: 3,
  notes: const [],
  playedAtMs: 0,
  speed: 0.5,
  inputSource: 'midi',
);

void main() {
  testWidgets('the step says the piece, its goal, and can be skipped at once', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text('Ode — right hand'), findsOneWidget);
    expect(find.text('Goal: 60%'), findsOneWidget);
    expect(find.text('Play'), findsOneWidget);
    expect(find.byKey(const Key('lesson-next')), findsNothing);
    await tester.tap(find.byKey(const Key('lesson-skip')));
    await tester.pumpAndSettle();
    expect(find.text('Well done.'), findsOneWidget);
    await _teardown(tester);
  });

  testWidgets('the player follows the lesson, and a goal reached comes back', (
    tester,
  ) async {
    final container = await _pump(tester);
    await _open(tester);
    expect(find.byType(PlayerScreen), findsOneWidget);
    expect(find.textContaining('Lesson · '), findsOneWidget);
    // Neither the buttons of the speed nor the other hand.
    expect(find.byTooltip('Slow down'), findsNothing);
    expect(find.byTooltip('Speed up'), findsNothing);
    expect(find.text('Left hand'), findsNothing);
    final data = container.read(playerProvider);
    expect(
      (data.speed, data.waitMode, data.selectedHands),
      (.5, true, Hand.right),
    );

    await _finish(tester, container, 84);
    expect(find.text('Well played!'), findsOneWidget);
    expect(find.text('Goal reached'), findsOneWidget);
    expect(
      find.text('Your first piece, from the staff to the keyboard.'),
      findsOneWidget,
    );
    // No ranking, no points, no question about the piece.
    expect(find.byType(SessionSummaryPage), findsNothing);
    await tester.tap(find.byKey(const Key('lesson-run-continue')));
    await _frames(tester, 30);

    expect(find.byType(PlayerScreen), findsNothing);
    expect(find.text('Passed, 84%'), findsOneWidget);
    expect(find.byKey(const Key('lesson-next')), findsOneWidget);
    final completion = container.read(courseCompletionProvider);
    expect(completion.isPassed('c1'), isTrue);
    expect(completion.stepBest, {pieceStepKey('c1', 1): 84});
    // It is not a piece of the player: neither played nor kept as a session.
    final kept = _prefsOf(container).store;
    expect(kept.keys.where((k) => k.contains('place')), isEmpty);
    expect(kept.containsKey(SessionSummaryStore.prefsKey), isFalse);
    expect(container.read(pendingLessonContextProvider), isNull);
    await _teardown(tester);
  });

  testWidgets('a goal missed plays again first, and never holds the lesson', (
    tester,
  ) async {
    final container = await _pump(tester);
    await _open(tester);
    await _finish(tester, container, 48);
    expect(find.text('Almost!'), findsOneWidget);
    expect(find.textContaining('12% more for the goal.'), findsOneWidget);
    expect(
      find.ancestor(
        of: find.text('Play again'),
        matching: find.byKey(const Key('lesson-run-replay')),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('lesson-run-replay')));
    await _frames(tester, 30);
    expect(find.byType(PlayerScreen), findsOneWidget);
    expect(container.read(playerProvider).lessonContext, isNotNull);

    await _finish(tester, container, 55);
    await tester.tap(find.byKey(const Key('lesson-run-continue')));
    await _frames(tester, 30);
    expect(find.text('Goal: 60%'), findsOneWidget);
    expect(find.byKey(const Key('lesson-next')), findsOneWidget);
    expect(container.read(courseCompletionProvider).isPassed('c1'), isFalse);
    await _teardown(tester);
  });

  testWidgets('the settings say what the lesson chose', (tester) async {
    await _pump(tester);
    await _open(tester);
    await tester.tap(find.byTooltip('Settings'));
    await _frames(tester, 12);
    expect(find.text('Chosen by the lesson'), findsOneWidget);
    expect(find.text('Right'), findsOneWidget);
    expect(find.text('Yes'), findsOneWidget);
    expect(find.text('Metronome'), findsOneWidget);
    expect(find.byType(SettingSlider), findsNothing);
    // The player stops its timers when it is left.
    Navigator.of(
      tester.element(find.byType(LessonPlayerScreen, skipOffstage: false)),
    ).popUntil((route) => route.isFirst);
    await _frames(tester, 30);
    await _teardown(tester);
  });

  testWidgets('an unknown piece says so and lets the lesson go on', (
    tester,
  ) async {
    await _pump(tester, bundled: 'nope');
    await tester.tap(find.byKey(const Key('piece-play')));
    await tester.pumpAndSettle();
    expect(find.textContaining('This piece is not available.'), findsOneWidget);
    expect(find.byKey(const Key('lesson-next')), findsOneWidget);
    expect(find.byType(PlayerScreen), findsNothing);
    await _teardown(tester);
  });

  testWidgets('each step of a lesson keeps its own result', (tester) async {
    await _pump(
      tester,
      manifest: _chain,
      prefs: FakePreferencesService({
        'courses.passed.v1': jsonEncode(['c1']),
        'courses.best.v1': jsonEncode({'c1': 99}),
        'courses.stepbest.v1': jsonEncode({'c1#1': 99}),
      }),
    );
    expect(find.text('Passed, 99%'), findsOneWidget);
    expect(find.text('Play again'), findsOneWidget);
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byKey(const Key('lesson-next')));
      await tester.pumpAndSettle();
    }
    expect(find.text('Ode — in rhythm'), findsOneWidget);
    expect(find.text('Goal: 60%'), findsOneWidget);
    expect(find.text('Play'), findsOneWidget);
    await _teardown(tester);
  });
}

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('piece-play')));
  await _frames(tester, 30);
}

/// Ends the run as the scorer does.
Future<void> _finish(
  WidgetTester tester,
  ProviderContainer container,
  double score,
) async {
  (container.read(performanceScorerProvider.notifier) as RunEnder).end(
    _result(score),
  );
  await _frames(tester, 30);
}

FakePreferencesService _prefsOf(ProviderContainer c) =>
    c.read(preferencesServiceProvider) as FakePreferencesService;
