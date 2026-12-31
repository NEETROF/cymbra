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

import '../components/fitted_title.dart';
import '../courses/course_manifest.dart';
import '../layout/device_class.dart';
import '../painters/lesson_path_painter.dart';
import '../services/course_catalog_service.dart';
import '../state/app_area.dart';
import '../state/course_completion_notifier.dart';
import '../state/daily_session.dart';
import '../state/practice_places.dart' show shownScore;
import '../state/today_ledger.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/redesign_theme.dart';
import '../widgets/build_chord_view.dart';
import '../widgets/course_diagram.dart';
import '../widgets/ear_choice_view.dart';
import '../widgets/keep_screen_awake.dart';
import '../widgets/lesson_celebration.dart';
import '../widgets/lesson_frame.dart';
import '../widgets/lesson_header.dart';
import '../widgets/lesson_media.dart';
import '../widgets/lesson_question.dart';
import '../widgets/lesson_staff.dart';
import '../widgets/name_note_view.dart';
import '../widgets/piece_block_view.dart';
import '../widgets/place_note_view.dart';
import '../widgets/play_key_view.dart';
import '../widgets/read_play_view.dart';
import '../widgets/rhythm_tap_view.dart';
import '../widgets/score_block_view.dart';
import 'learning_path_screen.dart' show PathUnit, pathUnitsOf;
import 'open_area.dart';

/// Opens the lesson player on [courseId] (change: add-notation-courses).
void openLessonPlayer(BuildContext context, String courseId) =>
    unawaited(pushFullScreen(context, LessonPlayerScreen(courseId: courseId)));

/// Opens the exercise of the day of a lesson already done (change:
/// add-music-daily-session).
void openLessonReview(BuildContext context, String courseId) => unawaited(
  pushFullScreen(context, LessonPlayerScreen(courseId: courseId, review: true)),
);

/// Runs a course's blocks at the user's pace: the question on the paper, the
/// answer below it. Skippable and leaveable at any time; reaching the end marks
/// the course completed (via [CourseCompletion]) and it stays replayable.
///
/// Drawings: `Refonte-lecon-*`.
class LessonPlayerScreen extends ConsumerStatefulWidget {
  const LessonPlayerScreen({
    super.key,
    required this.courseId,
    this.review = false,
  });

  final String courseId;

  /// Only its exercise of the day: it ends there, without completing anything.
  final bool review;

  @override
  ConsumerState<LessonPlayerScreen> createState() => _LessonPlayerScreenState();
}

class _LessonPlayerScreenState extends ConsumerState<LessonPlayerScreen> {
  int _index = 0;

  /// The last step is done: the end of the lesson is on the paper.
  bool _finished = false;

  /// Exercise results of this run, by step index: true = solved without a
  /// single wrong attempt. Skipped steps never enter the map.
  final Map<int, bool> _flawless = {};

  /// Steps whose gate has been satisfied (their Next is re-enabled).
  final Set<int> _satisfied = {};

  /// Whether the discreet "skip" escape hatch is visible for the current
  /// gated step — appears only after [_kSkipDelay], so the gate guides
  /// without ever trapping.
  bool _skipVisible = false;
  Timer? _skipTimer;

  static const Duration _kSkipDelay = Duration(seconds: 12);

  /// The blocks the player can show — dropping the ones it doesn't render
  /// (unsupported/unknown), so a forward-incompatible block never traps the user.
  List<CourseBlock> _steps(CourseManifest m) => widget.review
      ? [?exerciseOfDay(m.blocks, _day)]
      : m.blocks.where((b) => b is! UnsupportedBlock).toList();

  /// Read once: the exercise does not change at midnight.
  late final String _day = ref.read(localDayProvider);

  /// Whether [block] gates the Next control until the learner has done it.
  /// Questions gate too — answering (right OR wrong) unlocks, so nobody is
  /// forced into the correct answer, but nobody skips past unanswered either.
  static bool _gates(CourseBlock block) => switch (block) {
    ReadPlayBlock() ||
    NameNoteBlock() ||
    PlaceNoteBlock() ||
    RhythmTapBlock() ||
    EarChoiceBlock() ||
    BuildChordBlock() ||
    PlayKeyBlock() ||
    PieceBlock() ||
    QuestionBlock() => true,
    _ => false,
  };

  @override
  void dispose() {
    _skipTimer?.cancel();
    super.dispose();
  }

  /// Arms the skip escape hatch for a newly-entered gated step.
  void _armSkip(CourseBlock block) {
    _skipTimer?.cancel();
    _skipVisible = false;
    if (!_gates(block) || _satisfied.contains(_index)) return;
    _skipTimer = Timer(_kSkipDelay, () {
      if (mounted) setState(() => _skipVisible = true);
    });
  }

  /// The listing that follows this course in the catalogue order, if the
  /// catalogue is available and the app supports it — the "Continue" target.
  CourseListing? _nextListing() {
    final all = ref.read(coursesProvider).valueOrNull ?? const [];
    final supported = all
        .where((l) => l.schemaVersion <= kCourseSchemaVersion)
        .toList();
    final i = supported.indexWhere((l) => l.id == widget.courseId);
    if (i < 0 || i + 1 >= supported.length) return null;
    return supported[i + 1];
  }

  /// The unit of this course, its rank in the path and the course's in it.
  ({PathUnit unit, int rank, int lesson})? _place() {
    final units = pathUnitsOf(
      ref.watch(coursesProvider).valueOrNull ?? const [],
    );
    for (final (rank, unit) in units.indexed) {
      final lesson = unit.lessons.indexWhere((l) => l.id == widget.courseId);
      if (lesson >= 0) return (unit: unit, rank: rank, lesson: lesson);
    }
    return null;
  }

  void _finish(List<CourseBlock> steps) {
    _skipTimer?.cancel();
    final today = ref.read(todayLedgerProvider.notifier);
    if (widget.review) {
      // Skipped, it was not done.
      if (_flawless.isNotEmpty) unawaited(today.markReview(widget.courseId));
      _backToPath();
      return;
    }
    // A lesson taken again is not one of today's activities.
    if (!ref.read(courseCompletionProvider).isCompleted(widget.courseId)) {
      unawaited(today.markLesson(widget.courseId));
    }
    ref.read(courseCompletionProvider.notifier).markCompleted(widget.courseId);
    if (steps.isEmpty) {
      // Nothing was shown, so there is nothing to celebrate.
      Navigator.of(context).pop();
      return;
    }
    setState(() => _finished = true);
  }

  /// The rail is under the lesson: it shows the path once the lesson is left,
  /// even when the lesson was opened from the home.
  void _backToPath() {
    if (ref.read(pathVisibleProvider)) {
      ref.read(currentAreaProvider.notifier).select(AppArea.path);
    }
    Navigator.of(context).pop();
  }

  void _openNext(CourseListing next) => Navigator.of(context).pushReplacement(
    MaterialPageRoute<void>(
      builder: (_) => LessonPlayerScreen(courseId: next.id),
    ),
  );

  @override
  // A play surface: the interactive blocks are answered on the instrument, not
  // on the glass (change: keep-play-surfaces-awake).
  Widget build(BuildContext context) => KeepScreenAwake(
    child: RedesignTheme(child: Builder(builder: _screen)),
  );

  Widget _screen(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    final async = ref.watch(courseManifestProvider(widget.courseId));
    final manifest = async.valueOrNull;
    final steps = manifest == null ? const <CourseBlock>[] : _steps(manifest);
    final (side, header, bottom) = switch (drawnFormatOf(context)) {
      DeviceClass.phone => (16.0, 56.0, 14.0),
      DeviceClass.tablet => (36.0, 80.0, 32.0),
      DeviceClass.desktop => (40.0, 76.0, 28.0),
    };
    return Scaffold(
      body: SafeArea(
        // The home indicator of a phone stays under the paper's own margin.
        bottom: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(side, 0, side, bottom),
          child: Column(
            children: [
              SizedBox(
                height: header,
                child: LessonHeader(
                  title: resolveInline(manifest?.title ?? const {}, lang),
                  unit: resolveInline(_place()?.unit.title ?? const {}, lang),
                  done: _finished ? steps.length : _index,
                  total: steps.length,
                ),
              ),
              Expanded(
                child: switch (async) {
                  AsyncData(:final value?) => _run(value, steps, lang),
                  AsyncLoading() => const Center(
                    child: CircularProgressIndicator(),
                  ),
                  // Unknown or unpublished course, or a schema too recent.
                  _ => Center(
                    child: Icon(
                      Icons.school_outlined,
                      size: 40,
                      color: context.tokens.mutedText,
                    ),
                  ),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _run(CourseManifest m, List<CourseBlock> steps, String lang) {
    if (steps.isEmpty) {
      // Nothing to show: treat as instantly complete.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _finish(steps);
      });
      return const SizedBox.shrink();
    }
    if (_finished) return _end(steps, lang);
    final index = _index.clamp(0, steps.length - 1);
    final block = steps[index];
    final isLast = index == steps.length - 1;
    void goTo(int next) => setState(() {
      _index = next;
      _armSkip(steps[next.clamp(0, steps.length - 1)]);
    });
    // A piece passed before, on this device, holds nothing back.
    final passed =
        block is PieceBlock &&
        ref.watch(
          courseCompletionProvider.select(
            (s) =>
                shownScore(
                  s.stepBest[pieceStepKey(widget.courseId, index)] ?? 0,
                ) >=
                block.passPct,
          ),
        );
    // Advancing, used by the Next control, by a satisfied gate, and by the
    // late skip escape hatch.
    void advance() {
      if (passed) _flawless[index] = true;
      isLast ? _finish(steps) : goTo(index + 1);
    }

    // A gated step holds Next until its exercise reports completion; the
    // exercise records this run's first-try stat as it does.
    final gate = _gates(block) && !_satisfied.contains(index) && !passed;
    if (_skipTimer == null && gate) _armSkip(block);

    return LessonControls(
      onBack: index > 0 ? () => goTo(index - 1) : null,
      onNext: gate ? null : advance,
      // A piece is long: it can be skipped at once.
      onSkip: gate && (_skipVisible || block is PieceBlock) ? advance : null,
      isLast: isLast,
      child: _BlockView(
        // Rebuild the exercise from scratch when the step changes, so state
        // (queues, selections) never leaks across steps.
        key: ValueKey('lesson-block-$index'),
        courseId: widget.courseId,
        index: index,
        block: block,
        lang: lang,
        // The legacy playKey gate has no wrong-answer concept (stray keys just
        // don't count), so satisfying it counts as first-try.
        onSatisfied: () {
          if (_gates(block)) {
            _flawless[index] = _flawless[index] ?? true;
            _satisfied.add(index);
          }
          advance();
        },
        onCompleted: ({required bool flawless}) {
          _flawless[index] = _flawless[index] ?? flawless;
          _satisfied.add(index);
          advance();
        },
        // A question satisfies its gate WITHOUT advancing: the learner reads
        // the feedback and moves on at their own pace.
        onAnswered: ({required bool flawless}) {
          setState(() {
            // A piece played again until its goal is reached is a success.
            _flawless[index] = block is PieceBlock
                ? flawless || (_flawless[index] ?? false)
                : _flawless[index] ?? flawless;
            _satisfied.add(index);
            _skipTimer?.cancel();
            _skipVisible = false;
          });
        },
      ),
    );
  }

  Widget _end(List<CourseBlock> steps, String lang) {
    final completed = ref.watch(
      courseCompletionProvider.select((s) => s.completed),
    );
    final place = _place();
    final next = _nextListing();
    return LessonCelebration(
      stages: [
        if (place == null)
          LessonStage.done
        else
          for (final lesson in place.unit.lessons)
            lesson.id == widget.courseId || completed.contains(lesson.id)
                ? LessonStage.done
                : lesson.id == next?.id
                ? LessonStage.next
                : LessonStage.later,
      ],
      current: place?.lesson ?? 0,
      unit: place?.rank ?? 0,
      flawless: _flawless.values.where((f) => f).length,
      gated: steps.where(_gates).length,
      nextLessonTitle: next == null ? null : resolveInline(next.title, lang),
      onNext: () => _openNext(next!),
      onClose: _backToPath,
    );
  }
}

/// Renders one block. Interactive blocks report through [onCompleted] (with
/// this run's first-try flag) or the legacy [onSatisfied].
class _BlockView extends StatelessWidget {
  const _BlockView({
    super.key,
    required this.courseId,
    required this.index,
    required this.block,
    required this.lang,
    required this.onSatisfied,
    required this.onCompleted,
    required this.onAnswered,
  });

  final String courseId;
  final int index;
  final CourseBlock block;
  final String lang;

  /// Called by an interactive block once its gate is met (the lesson advances).
  final VoidCallback onSatisfied;

  /// Called by a v2 exercise with its first-try result (the lesson advances
  /// and the run's celebration stat grows).
  final void Function({required bool flawless}) onCompleted;

  /// Called by a question on its first answer: the gate opens (Next returns)
  /// but the lesson stays put so the feedback can be read.
  final void Function({required bool flawless}) onAnswered;

  @override
  Widget build(BuildContext context) => switch (block) {
    TextBlock(:final text) => LessonFrame(
      body: _TextStep(text: resolveInline(text, lang)),
    ),
    DiagramBlock(:final id, :final prompt, :final caption) => LessonFrame(
      prompt: resolveInline(prompt, lang),
      body: Padding(
        // Clear of the buttons, unless the caption keeps it so.
        padding: EdgeInsets.only(
          bottom: caption.isNotEmpty
              ? 0
              : context.metrics.compact
              ? 58
              : 84,
        ),
        child: CourseDiagram(id: id),
      ),
      note: resolveInline(caption, lang),
    ),
    ImageBlock(:final url, :final caption) => LessonMedia(
      url: resolveInline(url, lang),
      caption: resolveInline(caption, lang),
    ),
    VideoBlock(:final caption) => LessonMedia.video(
      caption: resolveInline(caption, lang),
    ),
    final QuestionBlock block => LessonQuestion(
      block: block,
      onAnswered: onAnswered,
    ),
    PlayKeyBlock(:final notes, :final prompt) => PlayKeyView(
      notes: notes,
      prompt: resolveInline(prompt, lang),
      onSatisfied: onSatisfied,
    ),
    ScoreBlock(:final musicXml, :final playable, :final prompt) =>
      ScoreBlockView(
        musicXml: musicXml,
        playable: playable,
        prompt: resolveInline(prompt, lang),
      ),
    final StaffBlock block => LessonFrame(
      body: LessonStaff(
        clef: block.clef,
        keyFifths: block.keyFifths,
        time: block.time,
        elements: block.elements,
        labels: block.labels,
        scale: LessonStaffScale.picture,
      ),
      note: resolveInline(block.caption, lang),
    ),
    final ReadPlayBlock block => ReadPlayView(
      block: block,
      onCompleted: onCompleted,
    ),
    final NameNoteBlock block => NameNoteView(
      block: block,
      onCompleted: onCompleted,
    ),
    final PlaceNoteBlock block => PlaceNoteView(
      block: block,
      onCompleted: onCompleted,
    ),
    final RhythmTapBlock block => RhythmTapView(
      block: block,
      onCompleted: onCompleted,
    ),
    final EarChoiceBlock block => EarChoiceView(
      block: block,
      onCompleted: onCompleted,
    ),
    final BuildChordBlock block => BuildChordView(
      block: block,
      onCompleted: onCompleted,
    ),
    final PieceBlock block => PieceBlockView(
      courseId: courseId,
      stepIndex: index,
      block: block,
      onPlayed: onAnswered,
    ),
    UnsupportedBlock() => const SizedBox.shrink(),
  };
}

/// An explanation, under an empty staff.
class _TextStep extends StatelessWidget {
  const _TextStep({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final space = compact ? 9.0 : 18.0;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        compact ? 24 : 38,
        compact ? 38 : 70,
        compact ? 24 : 38,
        // Clear of the buttons.
        compact ? 66 : 110,
      ),
      child: Column(
        children: [
          SizedBox(
            width: double.infinity,
            height: 4 * space + 2,
            child: CustomPaint(
              painter: QuietStaffPainter(
                color: context.tokens.line,
                space: space,
              ),
            ),
          ),
          SizedBox(height: compact ? 20 : 40),
          Expanded(child: PaperStatement(text: text)),
        ],
      ),
    );
  }
}
