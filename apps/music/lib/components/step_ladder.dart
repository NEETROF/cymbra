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

import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';

enum LadderStepState { done, current, later }

/// One level of a [StepLadder].
@immutable
class LadderStep {
  const LadderStep({required this.title, required this.state, this.detail});

  final String title;
  final String? detail;
  final LadderStepState state;
}

/// The levels of a badge from the first to the last, joined by a line.
///
/// Drawings: `Refonte-badges-*`.
class StepLadder extends StatelessWidget {
  const StepLadder({super.key, required this.steps});

  final List<LadderStep> steps;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (index, step) in steps.indexed)
        _Step(number: index + 1, step: step, isLast: index == steps.length - 1),
    ],
  );
}

const _numerals = ['I', 'II', 'III', 'IV', 'V', 'VI', 'VII', 'VIII', 'IX', 'X'];

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.step, required this.isLast});

  final int number;
  final LadderStep step;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final disc = compact ? 32.0 : 44.0;
    final (fill, border, ink) = switch (step.state) {
      LadderStepState.done => (tokens.accent, null, tokens.onAccent),
      LadderStepState.current => (tokens.surface, tokens.accent, tokens.text),
      LadderStepState.later => (tokens.raised, null, tokens.mutedText),
    };
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: isLast
            ? disc
            : context.byFormat(phone: 62, desktop: 112, tablet: 120),
      ),
      child: Stack(
        children: [
          if (!isLast)
            Positioned(
              left: disc / 2 - 1.5,
              top: disc,
              bottom: 0,
              width: 3,
              child: ColoredBox(
                color: step.state == LadderStepState.done
                    ? tokens.accent
                    : tokens.raised,
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: compact ? 12 : 16,
            children: [
              Container(
                width: disc,
                height: disc,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: fill,
                  border: border == null
                      ? null
                      : Border.all(color: border, width: 3),
                ),
                child: Text(
                  number <= _numerals.length
                      ? _numerals[number - 1]
                      : '$number',
                  style: context.type.title(
                    compact ? TitleSize.s13 : TitleSize.s16,
                    color: ink,
                  ),
                ),
              ),
              Expanded(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: disc),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        step.title,
                        style: context.type.title(
                          compact ? TitleSize.s15 : TitleSize.s19,
                          weight: FontWeight.w700,
                        ),
                      ),
                      if (step.detail case final detail?)
                        Text(
                          detail,
                          style: context.type.text(
                            compact ? TextSize.s13 : TextSize.s16,
                            color: step.state == LadderStepState.done
                                ? tokens.success
                                : tokens.mutedText,
                            height: 1.3,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
