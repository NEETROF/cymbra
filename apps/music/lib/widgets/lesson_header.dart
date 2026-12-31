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

import '../components/step_bar.dart';
import '../l10n/gen/app_localizations.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_type.dart';
import 'lesson_midi_chip.dart';

/// The line above the paper: leave, the lesson and its unit, the steps, the
/// instrument.
///
/// Drawings: `Refonte-lecon-*`, `Refonte-test-*`.
class LessonHeader extends StatelessWidget {
  const LessonHeader({
    super.key,
    required this.title,
    required this.unit,
    required this.done,
    required this.total,
    this.leaveLabel,
    this.stepLabel,
    this.look = StepLook.lesson,
  });

  final String title;
  final String unit;

  /// Steps behind the player, all of them once the lesson is over.
  final int done;
  final int total;

  /// Said of the cross and of the steps, where it is not a lesson.
  final String? leaveLabel;
  final String? stepLabel;
  final StepLook look;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final l10n = AppLocalizations.of(context);
    final step = done < total ? done + 1 : total;
    return Row(
      children: [
        Expanded(
          flex: compact ? 31 : 1,
          child: Row(
            children: [
              IconButton(
                key: const Key('lesson-leave'),
                tooltip: leaveLabel ?? l10n.lessonLeave,
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.close),
              ),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type
                          .title(
                            compact ? TitleSize.s16 : TitleSize.s20,
                            weight: FontWeight.w700,
                          )
                          .copyWith(height: 1.3),
                    ),
                    if (unit.isNotEmpty)
                      Text(
                        unit,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.muted(
                          compact ? TextSize.s12 : TextSize.s14,
                          weight: FontWeight.w500,
                          height: 1.3,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: Gaps.md),
        if (total > 0)
          Flexible(
            flex: compact ? 25 : 1,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: compact ? 250 : 480),
              child: StepBar(
                done: done,
                total: total,
                look: look,
                semanticLabel: stepLabel ?? l10n.lessonStep(step, total),
              ),
            ),
          ),
        const SizedBox(width: Gaps.md),
        Expanded(
          flex: compact ? 24 : 1,
          child: const Align(
            alignment: Alignment.centerRight,
            child: LessonMidiChip(),
          ),
        ),
      ],
    );
  }
}
