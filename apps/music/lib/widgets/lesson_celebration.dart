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
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../components/buttons.dart';
import '../components/fitted_title.dart';
import '../l10n/gen/app_localizations.dart';
import '../layout/device_class.dart';
import '../painters/celebration_motion.dart';
import '../painters/lesson_path_painter.dart';
import '../theme/app_theme.dart' show ButtonSize;
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'lesson_frame.dart';

/// The end of a lesson, on the same paper: where it sits in its unit, what was
/// right the first time, and the next lesson one touch away. The last lesson of a
/// unit, or of the path, says so instead.
///
/// Drawings: `Refonte-lecon-finie-*`, `Refonte-chapitre-fini-*`,
/// `Refonte-parcours-termine-*`.
class LessonCelebration extends StatelessWidget {
  const LessonCelebration({
    super.key,
    required this.stages,
    required this.current,
    required this.unit,
    required this.flawless,
    required this.gated,
    required this.nextLessonTitle,
    required this.onNext,
    required this.onClose,
    this.milestone = LessonMilestone.lesson,
    this.unitTitle = '',
    this.nextUnitTitle = '',
    this.onChoosePiece,
  });

  /// Where each lesson of the unit stands, in order.
  final List<LessonStage> stages;

  /// Rank of the lesson just finished, in [stages].
  final int current;

  /// Rank of the unit in the path.
  final int unit;

  /// Exercises right the first time, out of [gated]. Nothing is said when the
  /// lesson had none.
  final int flawless;
  final int gated;

  /// Null after the last lesson.
  final String? nextLessonTitle;
  final VoidCallback onNext;
  final VoidCallback onClose;

  /// What ends with this lesson.
  final LessonMilestone milestone;

  /// The unit it ends, and the one that follows.
  final String unitTitle;
  final String nextUnitTitle;

  /// What is left to do once the path is finished.
  final VoidCallback? onChoosePiece;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final following = switch (milestone) {
      LessonMilestone.path => l10n.homeChoose,
      _ when nextLessonTitle == null => null,
      _ => switch (milestone == LessonMilestone.unit && nextUnitTitle.isNotEmpty
          ? nextUnitTitle
          : nextLessonTitle!) {
        final title =>
          compact
              ? l10n.lessonContinueWithShort(title)
              : l10n.lessonContinueWith(title),
      },
    };
    return LessonEnding(
      picture: _UnitStaff(
        stages: stages,
        current: current,
        unit: unit,
        milestone: milestone,
      ),
      title: switch (milestone) {
        LessonMilestone.lesson => l10n.lessonCelebrationTitle,
        LessonMilestone.unit => l10n.unitCelebrationTitle,
        LessonMilestone.path => l10n.pathCelebrationTitle,
      },
      titleSize: context.metrics.compact ? TitleSize.s34 : TitleSize.s72,
      text: switch (milestone) {
        LessonMilestone.unit => l10n.unitCelebrationText(
          unitTitle,
          '${stages.length}',
        ),
        LessonMilestone.path => l10n.pathCelebrationText,
        LessonMilestone.lesson when gated > 0 => l10n.lessonCelebrationFlawless(
          flawless,
          gated,
        ),
        LessonMilestone.lesson => null,
      },
      textKey: const Key('lesson-celebration-stat'),
      air: switch (drawnFormatOf(context)) {
        DeviceClass.phone => (text: 0, actions: 18, bottom: 26),
        DeviceClass.tablet => (text: 0, actions: 72, bottom: 100),
        DeviceClass.desktop => (text: 0, actions: 60, bottom: 74),
      },
      close: (
        label: l10n.lessonBackToPath,
        width: context.metrics.compact ? 180 : 250,
      ),
      onClose: onClose,
      next: following == null
          ? null
          : (label: following, width: compact ? 330 : 470),
      nextIcon: milestone == LessonMilestone.path
          ? Icons.search
          : Icons.play_arrow,
      onNext: milestone == LessonMilestone.path
          ? onChoosePiece ?? onClose
          : onNext,
    );
  }
}

/// A button and the width it has at least.
typedef EndingAction = ({String label, double width});

/// Something is over, on the paper of a lesson: a [picture], what to say of it,
/// and the two ways on.
///
/// Drawings: `Refonte-lecon-finie-*`, `Refonte-test-resultat-*`.
class LessonEnding extends StatelessWidget {
  const LessonEnding({
    super.key,
    required this.picture,
    required this.title,
    required this.titleSize,
    required this.text,
    this.textKey,
    required this.air,
    required this.close,
    required this.onClose,
    required this.next,
    this.nextIcon = Icons.play_arrow,
    required this.onNext,
  });

  final Widget picture;
  final String title;
  final TitleSize titleSize;
  final String? text;
  final Key? textKey;

  /// Room above the text and the actions, and under them.
  final ({double text, double actions, double bottom}) air;
  final EndingAction close;
  final VoidCallback onClose;

  /// Null when nothing follows.
  final EndingAction? next;
  final IconData nextIcon;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) => LessonFrame(
    body: LayoutBuilder(
      builder: (context, room) => Column(
        children: [
          Expanded(child: picture),
          _title(context, room.maxWidth - 2 * Gaps.lg),
          SizedBox(height: air.text),
          if (text case final text?)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gaps.lg),
              child: Text(
                text,
                key: textKey,
                textAlign: TextAlign.center,
                style: context.type.muted(
                  context.metrics.compact ? TextSize.s16 : TextSize.s24,
                  weight: FontWeight.w500,
                ),
              ),
            ),
          SizedBox(height: air.actions),
          _actions(context),
          SizedBox(height: air.bottom),
        ],
      ),
    ),
  );

  /// On one line: the size gives way before the picture does.
  Widget _title(BuildContext context, double width) => Text(
    title,
    textAlign: TextAlign.center,
    style: fittedTitle(
      context,
      texts: [title],
      wanted: titleSize,
      weight: FontWeight.w800,
      height: 1.4,
      room: Size(
        width,
        MediaQuery.textScalerOf(context).scale(titleSize.size) * 1.4 + 2,
      ),
    ),
  );

  Widget _actions(BuildContext context) {
    final compact = context.metrics.compact;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gaps.lg),
      child: ButtonScale(
        size: compact ? ButtonSize.medium : ButtonSize.large,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: compact ? 14 : 16,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(minWidth: close.width),
              child: ElevatedButton(
                key: const Key('lesson-celebration-close'),
                onPressed: onClose,
                child: Text(close.label),
              ),
            ),
            if (next case final next?)
              Flexible(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: next.width),
                  child: FilledButton.icon(
                    key: const Key('lesson-celebration-next'),
                    onPressed: onNext,
                    icon: Icon(nextIcon),
                    label: Text(
                      next.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The lessons of the unit as the notes of a staff, which celebrates once: when it
/// is shown first.
class _UnitStaff extends StatefulWidget {
  const _UnitStaff({
    required this.stages,
    required this.current,
    required this.unit,
    required this.milestone,
  });

  final List<LessonStage> stages;
  final int current;
  final int unit;
  final LessonMilestone milestone;

  @override
  State<_UnitStaff> createState() => _UnitStaffState();
}

class _UnitStaffState extends State<_UnitStaff>
    with SingleTickerProviderStateMixin {
  late final _time = AnimationController(
    vsync: this,
    duration: celebrationTime,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    unawaited(HapticFeedback.lightImpact());
    if (MediaQuery.disableAnimationsOf(context)) {
      _time.value = 1;
    } else {
      unawaited(_time.forward());
    }
  }

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final tokens = context.tokens;
    return LayoutBuilder(
      builder: (context, constraints) {
        // The clef goes past both sides of the staff.
        final space = math.min(
          compact ? 14.0 : 28.0,
          constraints.maxHeight / 8,
        );
        final margin = compact ? 24.0 : 38.0;
        final (:first, :step) = _placing(constraints.maxWidth, margin, space);
        return RepaintBoundary(
          child: AnimatedBuilder(
            animation: _time,
            builder: (context, _) {
              final motion = StaffMotion(
                _time.value * celebrationTime.inMilliseconds,
                widget.milestone,
              );
              final last = first + (widget.stages.length - 1) * step;
              return CustomPaint(
                size: Size(constraints.maxWidth, constraints.maxHeight),
                painter: LessonPathPainter(
                  tokens: tokens,
                  top: constraints.maxHeight / 2 - 2 * space,
                  space: space,
                  radius: space * .9,
                  stem: space * 2.9,
                  staff: true,
                  margin: margin,
                  clef: tokens.text,
                  clefLeft: margin + 4,
                  emptyHead: tokens.paper,
                  strings: switch (motion.plucked) {
                    final seconds? => (
                      x: first + widget.current * step,
                      seconds: seconds,
                    ),
                    null => null,
                  },
                  closing: _isLesson
                      ? null
                      : (
                          x: last + space * 3.4,
                          grown: motion.bar,
                          isFinal: widget.milestone == LessonMilestone.path,
                        ),
                  notes: [
                    for (final (i, stage) in widget.stages.indexed)
                      _note(i, stage, first + i * step, space, motion),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  bool get _isLesson => widget.milestone == LessonMilestone.lesson;

  /// Where the first note is, and how far apart they are.
  ({double first, double step}) _placing(
    double width,
    double margin,
    double space,
  ) {
    final compact = context.metrics.compact;
    final count = widget.stages.length;
    final clef = margin + space * 4;
    if (!_isLesson) {
      // Room for the bar that closes the staff.
      final step = math.min(
        compact ? 80.0 : 128.0,
        (width - clef - margin - space * 4.4) / count,
      );
      return (
        first: math.max(clef + step / 2, (width - step * (count - 1)) / 2),
        step: step,
      );
    }
    final step = count == 0
        ? 0.0
        : math.min(
            compact ? 90.0 : 143.0,
            (width - clef - margin) / (count + .5),
          );
    return (
      first:
          math.max(clef, (width - step * (count - 1)) / 2 - step * .5) +
          step * .25,
      step: step,
    );
  }

  LessonNote _note(
    int index,
    LessonStage stage,
    double x,
    double space,
    StaffMotion motion,
  ) {
    final finished = index == widget.current;
    final next = stage == LessonStage.next;
    return LessonNote(
      x: x,
      // A scale that goes up to the bar, or the tune of the unit.
      line: _isLesson
          ? lessonLine(unit: widget.unit, lesson: index)
          : math.max(0, 8 - index),
      stage: switch (stage) {
        _ when finished => motion.isDone ? stage : LessonStage.next,
        LessonStage.next when !motion.isNextLit => LessonStage.later,
        _ => stage,
      },
      halo: finished && _isLesson,
      glow: motion.halo,
      scale: finished
          ? motion.finishedScale
          : next
          ? motion.nextScale
          : 1,
      lift: motion.lift(index) * space * .93,
      ripple: finished ? motion.ripple : null,
    );
  }
}
