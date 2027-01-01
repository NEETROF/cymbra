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
/// Drawings: `Refonte-badges-*`; along the width, `Refonte-aide-profil-debout-*`.
class StepLadder extends StatelessWidget {
  const StepLadder({super.key, required this.steps, this.axis = Axis.vertical});

  final List<LadderStep> steps;
  final Axis axis;

  @override
  Widget build(BuildContext context) => switch (axis) {
    Axis.vertical => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, step) in steps.indexed)
          _Step(
            number: index + 1,
            step: step,
            isLast: index == steps.length - 1,
          ),
      ],
    ),
    Axis.horizontal => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (index, step) in steps.indexed)
          Expanded(
            child: _StepAcross(
              number: index + 1,
              step: step,
              before: index == 0 ? null : steps[index - 1].state,
              isLast: index == steps.length - 1,
            ),
          ),
      ],
    ),
  };
}

const _numerals = ['I', 'II', 'III', 'IV', 'V', 'VI', 'VII', 'VIII', 'IX', 'X'];

/// The line from a level to the next one.
Color _lineAfter(CymbraTokens tokens, LadderStepState state) =>
    state == LadderStepState.done ? tokens.accent : tokens.raised;

class _Disc extends StatelessWidget {
  const _Disc({required this.number, required this.state, required this.size});

  final int number;
  final LadderStepState state;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final (fill, border, ink) = switch (state) {
      LadderStepState.done => (tokens.accent, null, tokens.onAccent),
      LadderStepState.current => (tokens.surface, tokens.accent, tokens.text),
      LadderStepState.later => (tokens.raised, null, tokens.mutedText),
    };
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: fill,
        border: border == null ? null : Border.all(color: border, width: 3),
      ),
      child: Text(
        number <= _numerals.length ? _numerals[number - 1] : '$number',
        style: context.type.title(
          context.metrics.compact ? TitleSize.s13 : TitleSize.s16,
          color: ink,
        ),
      ),
    );
  }
}

/// A level among others side by side: its disc on the line, its words under it.
class _StepAcross extends StatelessWidget {
  const _StepAcross({
    required this.number,
    required this.step,
    required this.before,
    required this.isLast,
  });

  final int number;
  final LadderStep step;

  /// The level on its left, or null for the first one.
  final LadderStepState? before;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    Widget line(Color? color) => Expanded(
      child: SizedBox(
        height: 3,
        child: color == null ? null : ColoredBox(color: color),
      ),
    );
    return Column(
      children: [
        Row(
          children: [
            line(before == null ? null : _lineAfter(tokens, before!)),
            _Disc(number: number, state: step.state, size: 40),
            line(isLast ? null : _lineAfter(tokens, step.state)),
          ],
        ),
        const SizedBox(height: Gaps.xs),
        Text(
          step.title,
          textAlign: TextAlign.center,
          style: context.type.title(TitleSize.s16, weight: FontWeight.w700),
        ),
        if (step.detail case final detail?)
          Text(
            detail,
            textAlign: TextAlign.center,
            style: context.type.text(
              TextSize.s13,
              color: step.state == LadderStepState.done
                  ? tokens.success
                  : tokens.mutedText,
              height: 1.3,
            ),
          ),
      ],
    );
  }
}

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
              child: ColoredBox(color: _lineAfter(tokens, step.state)),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: compact ? 12 : 16,
            children: [
              _Disc(number: number, state: step.state, size: disc),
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
