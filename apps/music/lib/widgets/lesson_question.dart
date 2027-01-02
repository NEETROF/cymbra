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

import '../components/answer_tiles.dart';
import '../courses/answer_order.dart';
import '../courses/course_manifest.dart';
import '../courses/lesson_sounder.dart';
import '../l10n/gen/app_localizations.dart';
import '../painters/figures_painter.dart';
import '../services/audio_service.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart' show TitleSize;
import 'lesson_frame.dart';
import 'lesson_keyboard.dart';

/// A choice question: the answer is judged at once, and the player goes on when
/// they want. With [QuestionBlock.keyboard], a piano that sounds sits on the
/// paper, because a question that says "look at the keyboard" must show one. With
/// [QuestionBlock.figures], the notes stand over their answers, and the right one
/// lights up with its answer.
///
/// Drawings: `Refonte-lecon-question-*`.
class LessonQuestion extends ConsumerStatefulWidget {
  const LessonQuestion({
    super.key,
    required this.block,
    required this.onAnswered,
  });

  final QuestionBlock block;

  /// Reports the FIRST answer (its correctness = the first-try stat); later
  /// taps are free exploration and change nothing upstream.
  final void Function({required bool flawless}) onAnswered;

  @override
  ConsumerState<LessonQuestion> createState() => _LessonQuestionState();
}

class _LessonQuestionState extends ConsumerState<LessonQuestion> {
  int? _selected;
  LessonSounder? _sounder;

  @override
  void initState() {
    super.initState();
    if (widget.block.keyboard) {
      _sounder = LessonSounder(ref.read(audioServiceProvider));
    }
  }

  @override
  void dispose() {
    _sounder?.dispose();
    super.dispose();
  }

  void _choose(int index) {
    final first = _selected == null;
    setState(() => _selected = index);
    if (first) {
      widget.onAnswered(flawless: index == widget.block.answerIndex);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final compact = context.metrics.compact;
    final b = widget.block;
    final selected = _selected;
    final right = selected == b.answerIndex;
    final feedback = resolveInline(b.feedback, lang);
    return LessonFrame(
      prompt: resolveInline(b.prompt, lang),
      promptSize: compact
          ? (b.keyboard ? TitleSize.s19 : TitleSize.s25)
          : (b.keyboard ? TitleSize.s32 : TitleSize.s46),
      body: b.keyboard
          ? Center(
              child: ConstrainedBox(
                constraints: compact
                    ? const BoxConstraints(maxWidth: 560, maxHeight: 130)
                    : const BoxConstraints(maxWidth: 1000, maxHeight: 240),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Gaps.lg),
                  child: LessonKeyboard(
                    paintKey: const Key('question-keyboard'),
                    rangeTargets: const [60],
                    onKeyDown: (pitch) => _sounder?.tap(pitch),
                  ),
                ),
              ),
            )
          : b.figures.isEmpty
          ? null
          // The answers name them.
          : ExcludeSemantics(
              child: Builder(
                builder: (context) => CustomPaint(
                  key: const Key('question-figures'),
                  size: Size.infinite,
                  painter: FiguresPainter(
                    compact: compact,
                    figures: [
                      for (final i in shownAnswers(b))
                        (
                          b.figures[i],
                          selected != null && i == b.answerIndex
                              ? context.tokens.success
                              : context.tokens.mutedText,
                        ),
                    ],
                  ),
                ),
              ),
            ),
      note: switch (selected) {
        null => '',
        _ when right => feedback.isEmpty ? l10n.lessonQuizCorrect : feedback,
        _ => '${l10n.lessonQuizWrong} $feedback'.trim(),
      },
      noteTone: right ? LessonNoteTone.right : LessonNoteTone.wrong,
      answer: AnswerTiles(
        size: compact ? TitleSize.s20 : TitleSize.s30,
        answers: [
          for (final i in shownAnswers(b))
            Answer(
              key: Key('lesson-option-$i'),
              label: resolveInline(b.options[i], lang),
              onPressed: () => _choose(i),
              tone: selected != null && i == b.answerIndex
                  ? AnswerTone.right
                  : selected == i
                  ? AnswerTone.wrong
                  : AnswerTone.neutral,
            ),
        ],
      ),
    );
  }
}
