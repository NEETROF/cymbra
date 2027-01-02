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

import '../components/hero_figure.dart';
import '../components/cards.dart';
import '../components/page_button.dart';
import '../components/panel.dart';
import '../components/quiet_buttons.dart';
import '../components/score_bar.dart';
import '../components/text_height.dart';
import '../l10n/gen/app_localizations.dart';
import '../painters/excerpt_painter.dart';
import '../state/lesson_context.dart';
import '../state/practice_places.dart' show shownScore;
import '../state/run_review.dart';
import '../state/session_summary.dart';
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import '../theme/redesign_theme.dart';
import 'end_of_piece_page.dart';
import 'mistake_replay.dart';
import 'run_step_view.dart' show openingSlots;

/// Opens the end of a piece played in a lesson. Returns whether to play it again,
/// rather than going back to the lesson.
Future<bool> showLessonRunSummary(
  BuildContext context,
  SessionResult result, {
  required ReplayScore score,
  required LessonContext lesson,
}) async =>
    await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        fullscreenDialog: true,
        // The player must make an explicit choice: the back button does nothing.
        builder: (_) => PopScope(
          canPop: false,
          child: RedesignTheme(
            child: LessonRunSummary(
              result: result,
              score: score,
              lesson: lesson,
            ),
          ),
        ),
      ),
    ) ??
    false;

/// The end of a piece in a lesson: its goal, and the way back. The main action
/// goes on when the goal is reached and plays again when it is not; neither is
/// ever refused (change: add-music-piece-lessons).
///
/// Drawings: `Refonte-lecon-morceau-reussi-*`, `Refonte-lecon-morceau-presque-*`.
class LessonRunSummary extends StatefulWidget {
  const LessonRunSummary({
    super.key,
    required this.result,
    required this.score,
    required this.lesson,
  });

  final SessionResult result;
  final ReplayScore score;
  final LessonContext lesson;

  @override
  State<LessonRunSummary> createState() => _LessonRunSummaryState();
}

class _LessonRunSummaryState extends State<LessonRunSummary> {
  late final RunReview _review = RunReview.of(widget.score, widget.result);

  int get _score => shownScore(widget.result.overallSyncPct);
  int get _goal => widget.lesson.passPct;
  bool get _reached => widget.lesson.passes(widget.result);

  void _leave({required bool replay}) => Navigator.of(context).pop(replay);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return EndOfPiecePage(
      header: EndOfPieceHeader(
        title: widget.result.title,
        detail: l10n.lessonRunInfo(
          widget.lesson.hands.name,
          l10n.summaryPercent((widget.lesson.speed * 100).round()),
        ),
        closeLabel: l10n.lessonRunClose,
        onClose: () => _leave(replay: false),
      ),
      column: _column(context, l10n),
      card: PaperSurface(
        child: Builder(builder: (context) => _card(context, l10n)),
      ),
      bar: EndOfPieceBar(buttons: _buttons(context, l10n)),
    );
  }

  Widget _column(BuildContext context, AppLocalizations l10n) {
    final compact = context.metrics.compact;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: compact ? 1 : 12),
        Transform.translate(
          offset: Offset(compact ? 0 : -2, 0),
          child: HeroFigure(text: l10n.summaryPercent(_score)),
        ),
        SizedBox(height: compact ? 3 : 8),
        Text(
          _reached ? l10n.lessonRunReached : l10n.pieceStepGoal(_goal),
          style: context.type.title(
            compact ? TitleSize.s16 : TitleSize.s24,
            weight: FontWeight.w700,
            color: _reached ? context.tokens.success : null,
          ),
        ),
      ],
    );
  }

  Widget _card(BuildContext context, AppLocalizations l10n) {
    final compact = context.metrics.compact;
    return EndOfPieceWords(
      title: _reached ? l10n.lessonRunWell : l10n.lessonRunAlmost,
      text: !_reached
          ? l10n.lessonRunMissing(_goal - _score)
          : widget.lesson.firstPiece
          ? l10n.lessonRunFirst
          : l10n.lessonRunDone,
      titleSize: compact ? TitleSize.s34 : TitleSize.s72,
      opening: ExcludeSemantics(
        child: CustomPaint(
          size: Size.infinite,
          painter: ExcerptPainter(
            score: widget.score,
            slots: openingSlots(widget.score, most: 4),
            tokens: context.tokens,
            marks: _review.marks,
            opening: true,
            handStems: true,
          ),
        ),
      ),
      score: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: compact ? 5 : 9,
        children: [
          ScoreBar(
            value: _score / 100,
            steps: [_goal / 100],
            masteredAt: double.infinity,
            height: compact ? 14 : 20,
            behind: context.tokens.paper,
            semanticLabel: l10n.lessonRunBar(_score, _goal),
          ),
          SizedBox(
            height: heightForText(context, compact ? 18 : 22),
            child: ExcludeSemantics(
              child: ScoreStepMark(
                at: _goal,
                label: l10n.lessonRunGoal,
                main: true,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buttons(BuildContext context, AppLocalizations l10n) {
    final compact = context.metrics.compact;
    void replay() => _leave(replay: true);
    void goOn() => _leave(replay: false);
    void review() =>
        showMistakeReplay(context, _review, canPractise: false).ignore();
    final notes = compact ? l10n.stepReviewShort : l10n.stepReview;
    const replayKey = Key('lesson-run-replay');
    const reviewKey = Key('lesson-run-review');
    const goOnKey = Key('lesson-run-continue');
    Widget onPage(Key key, String label, VoidCallback onPressed) => WideButton(
      width: compact ? (key == goOnKey ? 172 : 140) : 220,
      child: PageButton(
        key: key,
        onPressed: onPressed,
        size: compact ? ButtonSize.medium : ButtonSize.large,
        label: label,
      ),
    );
    if (_reached) {
      return [
        PlainButton(
          key: replayKey,
          onPressed: replay,
          icon: Icons.replay_rounded,
          label: l10n.summaryReplayShort,
        ),
        onPage(reviewKey, notes, review),
        WideButton(
          width: compact ? 190 : 250,
          child: FilledButton(
            key: goOnKey,
            onPressed: goOn,
            child: Text(l10n.lessonRunContinue),
          ),
        ),
      ];
    }
    return [
      PlainButton(key: reviewKey, onPressed: review, label: notes),
      onPage(goOnKey, l10n.lessonRunContinue, goOn),
      WideButton(
        width: compact ? 130 : 180,
        child: FilledButton.icon(
          key: replayKey,
          onPressed: replay,
          icon: const Icon(Icons.replay_rounded),
          label: Text(l10n.summaryReplayShort),
        ),
      ),
    ];
  }
}
