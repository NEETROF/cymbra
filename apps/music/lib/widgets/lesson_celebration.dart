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

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../components/buttons.dart';
import '../components/fitted_title.dart';
import '../l10n/gen/app_localizations.dart';
import '../layout/device_class.dart';
import '../painters/lesson_path_painter.dart';
import '../theme/app_theme.dart' show ButtonSize;
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'lesson_frame.dart';

/// The end of a lesson, on the same paper: where it sits in its unit, what was
/// right the first time, and the next lesson one touch away.
///
/// Drawings: `Refonte-lecon-finie-*`.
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return LessonEnding(
      picture: _UnitStaff(stages: stages, current: current, unit: unit),
      title: l10n.lessonCelebrationTitle,
      titleSize: context.metrics.compact ? TitleSize.s34 : TitleSize.s72,
      text: gated > 0 ? l10n.lessonCelebrationFlawless(flawless, gated) : null,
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
      next: switch (nextLessonTitle) {
        final title? => (
          label: context.metrics.compact
              ? l10n.lessonContinueWithShort(title)
              : l10n.lessonContinueWith(title),
          width: context.metrics.compact ? 330 : 470,
        ),
        null => null,
      },
      onNext: onNext,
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
                    icon: const Icon(Icons.play_arrow),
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

/// The lessons of the unit as the notes of a staff.
class _UnitStaff extends StatelessWidget {
  const _UnitStaff({
    required this.stages,
    required this.current,
    required this.unit,
  });

  final List<LessonStage> stages;
  final int current;
  final int unit;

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
        final clef = margin + space * 4;
        final step = stages.isEmpty
            ? 0.0
            : math.min(
                compact ? 90.0 : 143.0,
                (constraints.maxWidth - clef - margin) / (stages.length + .5),
              );
        final first =
            math.max(
              clef,
              (constraints.maxWidth - step * (stages.length - 1)) / 2 -
                  step * .5,
            ) +
            step * .25;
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
            notes: [
              for (final (i, stage) in stages.indexed)
                LessonNote(
                  x: first + i * step,
                  line: lessonLine(unit: unit, lesson: i),
                  stage: stage,
                  halo: i == current,
                ),
            ],
          ),
        );
      },
    );
  }
}
