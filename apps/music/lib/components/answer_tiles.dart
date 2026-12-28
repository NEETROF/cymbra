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
import 'fitted_title.dart';

/// What an [Answer] says about itself.
enum AnswerTone {
  /// One answer among several.
  neutral,

  /// The thing to do now.
  main,
  right,
  wrong,
}

/// One large area to touch.
class Answer {
  const Answer({
    required this.label,
    required this.onPressed,
    this.key,
    this.icon,
    this.tone = AnswerTone.neutral,
    this.onTouched,
  });

  final Key? key;
  final String label;

  /// Called when the finger lifts.
  final VoidCallback? onPressed;

  /// Called as soon as the finger lands, for what is played in time. Replaces
  /// [onPressed], which a screen reader still uses.
  final VoidCallback? onTouched;

  /// Drawn before the label. [AnswerTone.right] and [AnswerTone.wrong] bring
  /// their own, so the colour is never the only sign.
  final IconData? icon;
  final AnswerTone tone;
}

/// The answers under a question, side by side and filling the height.
///
/// They share one text size, the largest at which every label fits.
///
/// Drawings: `Refonte-lecon-nommer-*`, `Refonte-lecon-question-*`,
/// `Refonte-lecon-rythme-*`.
class AnswerTiles extends StatelessWidget {
  const AnswerTiles({
    super.key,
    required this.answers,
    this.size,
    this.weight = FontWeight.w700,
  });

  final List<Answer> answers;

  /// Largest text size to try.
  final TitleSize? size;
  final FontWeight weight;

  static IconData? _iconOf(Answer answer) => switch (answer.tone) {
    AnswerTone.right => Icons.check_circle,
    AnswerTone.wrong => Icons.close,
    _ => answer.icon,
  };

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final gap = compact ? 10.0 : 16.0;
    final wanted = size ?? (compact ? TitleSize.s22 : TitleSize.s34);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width =
            (constraints.maxWidth - gap * (answers.length - 1)) /
            answers.length;
        final style = fittedTitle(
          context,
          texts: [for (final answer in answers) answer.label],
          wanted: wanted,
          weight: weight,
          // Room is kept for an icon, so that the text does not change size
          // when the answer is judged.
          room: Size(
            width - 2 * Gaps.lg - wanted.size * 1.5,
            constraints.maxHeight - 2 * Gaps.sm,
          ),
        );
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: gap,
          children: [
            for (final answer in answers)
              Expanded(
                child: _Tile(
                  key: answer.key,
                  answer: answer,
                  icon: _iconOf(answer),
                  style: style,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    super.key,
    required this.answer,
    required this.icon,
    required this.style,
  });

  final Answer answer;
  final IconData? icon;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final (background, foreground) = switch (answer.tone) {
      AnswerTone.neutral => (tokens.surface, tokens.text),
      AnswerTone.main => (tokens.accent, tokens.onAccent),
      AnswerTone.right => (
        tokens.success,
        tokens.brightness == Brightness.dark
            ? const Color(0xFF0B2A1C)
            : const Color(0xFFFFFFFF),
      ),
      AnswerTone.wrong => (tokens.error, tokens.onError),
    };
    return Semantics(
      button: true,
      enabled: answer.onPressed != null,
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(compact ? 16 : 24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTapDown: answer.onTouched == null
              ? null
              : (_) => answer.onTouched!(),
          onTap: answer.onTouched == null ? answer.onPressed : () {},
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gaps.lg),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: Gaps.sm,
                children: [
                  if (icon case final icon?)
                    Icon(icon, color: foreground, size: style.fontSize! * 1.1),
                  Flexible(
                    child: Text(
                      answer.label,
                      textAlign: TextAlign.center,
                      style: style.copyWith(color: foreground),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
