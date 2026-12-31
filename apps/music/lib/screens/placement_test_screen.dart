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

import '../components/step_bar.dart' show StepLook;
import '../courses/course_manifest.dart' show RhythmTapBlock;
import '../l10n/gen/app_localizations.dart';
import '../state/home_pieces.dart';
import '../state/path_placement.dart';
import '../state/placement_core.dart';
import '../theme/redesign_theme.dart';
import '../widgets/keep_screen_awake.dart';
import '../widgets/lesson_frame.dart';
import '../widgets/lesson_header.dart';
import '../widgets/lesson_page.dart';
import '../widgets/placement_notes_view.dart';
import '../widgets/placement_result.dart';
import '../widgets/rhythm_tap_view.dart';
import 'lesson_player_screen.dart';
import 'open_area.dart';

/// Opens the placement test of the learning path.
void openPlacementTest(BuildContext context) =>
    unawaited(pushFullScreen(context, const PlacementTestScreen()));

/// A few exercises, one after the other, then the lesson to start at (change:
/// add-music-placement-test). It says nothing of a failure, and shows no time.
///
/// Drawings: `Refonte-test-*`.
class PlacementTestScreen extends ConsumerWidget {
  const PlacementTestScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final run = ref.watch(placementTestProvider);
    final isOver = run.found != null;
    final total = placementExercises.length;
    final step = l10n.placementStep(run.answers.length + 1, total);
    return KeepScreenAwake(
      child: RedesignTheme(
        child: LessonPage(
          header: LessonHeader(
            title: l10n.placementTitle,
            unit: isOver ? l10n.placementOver : step,
            done: run.answers.length,
            // No steps once it is over.
            total: isOver ? 0 : total,
            leaveLabel: l10n.placementLeave,
            stepLabel: step,
            look: StepLook.test,
          ),
          child: isOver ? _Result(run: run) : _Exercise(run: run),
        ),
      ),
    );
  }
}

class _Exercise extends ConsumerWidget {
  const _Exercise({required this.run});

  final PlacementRun run;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final test = ref.read(placementTestProvider.notifier);
    final exercise = run.exercise;
    // Nothing goes from one exercise to the next.
    final key = ValueKey(exercise.unit);
    final prompt = switch (exercise.ask) {
      PlacementAsk.notes => l10n.placementNotes,
      PlacementAsk.rhythm => l10n.placementRhythm,
      PlacementAsk.hands => l10n.placementHands,
      PlacementAsk.signs => l10n.placementSigns,
    };
    return LessonControls(
      onBack: null,
      onNext: null,
      onSkip: () => test.answer(passed: false),
      skipLabel: l10n.placementUnknown,
      child: exercise.ask == PlacementAsk.rhythm
          ? RhythmTapView.once(
              key: key,
              block: RhythmTapBlock(
                bpm: 72,
                beats: 4,
                beatType: 4,
                pattern: exercise.rhythm,
                prompt: {Localizations.localeOf(context).languageCode: prompt},
              ),
              onJudged: (mistakes) =>
                  test.answer(passed: mistakes <= forgivenMistakes),
            )
          : PlacementNotesView(
              key: key,
              prompt: prompt,
              chords: exercise.chords,
              onJudged: (passed) => test.answer(passed: passed),
            ),
    );
  }
}

class _Result extends ConsumerWidget {
  const _Result({required this.run});

  final PlacementRun run;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lesson = run.starts[run.found!];
    final before = ref
        .watch(pianoLessonsProvider)
        .takeWhile((other) => other.id != lesson.id)
        .length;
    return PlacementResult(
      run: run,
      before: before,
      onPath: () => Navigator.of(context).pop(),
      onStart: (lesson) => unawaited(
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => LessonPlayerScreen(courseId: lesson.id),
          ),
        ),
      ),
    );
  }
}
