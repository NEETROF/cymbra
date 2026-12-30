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

import '../components/buttons.dart';
import '../components/cards.dart';
import '../components/hero_figure.dart';
import '../components/link_card.dart';
import '../components/page_button.dart';
import '../components/panel.dart';
import '../components/score_bar.dart';
import '../components/text_height.dart';
import '../l10n/gen/app_localizations.dart';
import '../painters/excerpt_painter.dart';
import '../state/practice_places.dart';
import '../state/recent_pieces.dart';
import '../state/run_review.dart';
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'kit_parts.dart';
import 'run_part_name.dart';

/// What the end of a piece says first: its place is free, it is mastered, or a
/// hand is missing (change: add-music-practice-places). [piece] is as it was
/// before the run, and [opening] has every note of its first measures.
typedef SummaryStep = ({RunStep step, PlayedPiece piece, ReplayScore opening});

/// The score, and what it is compared with.
class RunStepColumn extends StatelessWidget {
  const RunStepColumn({
    super.key,
    required this.step,
    required this.ranking,
    required this.rating,
    required this.onScores,
  });

  final RunStep step;
  final Widget ranking;

  /// Null when the player has nothing to say about the piece.
  final Widget? rating;
  final VoidCallback onScores;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final link = step.kind == RunStepKind.partial
        ? _whole(context, l10n)
        : ranking;
    final top = [
      SizedBox(height: compact ? 1 : 12),
      Transform.translate(
        offset: Offset(compact ? 0 : -2, 0),
        child: HeroFigure(
          text: l10n.summaryPercent(shownScore(step.run.score)),
        ),
      ),
      SizedBox(height: compact ? 3 : 8),
      SizedBox(
        height: heightForText(context, compact ? 22 : 34),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: _under(context, l10n),
        ),
      ),
    ];
    if (!compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...top,
          const SizedBox(height: 43),
          link,
          const SizedBox(height: 37),
          ?rating,
        ],
      );
    }
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [...top, const SizedBox(height: 15), ?rating],
        ),
        // Level with the bottom of the buttons, as the ranking of the detail.
        Padding(
          padding: const EdgeInsets.only(top: Gaps.sm, bottom: 48),
          child: link,
        ),
      ],
    );
  }

  Widget _under(BuildContext context, AppLocalizations l10n) {
    final compact = context.metrics.compact;
    final tokens = context.tokens;
    TextStyle title(Color color) => context.type.title(
      compact ? TitleSize.s16 : TitleSize.s24,
      weight: FontWeight.w700,
      color: color,
    );
    if (step.run.part case final part?) {
      return Text(
        part.hand == null
            ? runPartName(l10n, part)
            : l10n.stepPlayedHand(part.hand!),
        style: title(part.hand == 'right' ? tokens.rightHand : tokens.leftHand),
      );
    }
    final before = step.before;
    if (before == null || step.run.score <= before) {
      return const SizedBox.shrink();
    }
    final former = shownScore(before);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      spacing: compact ? 10 : 12,
      children: [
        Text(l10n.stepRecord, style: title(tokens.success)),
        Text(
          compact ? l10n.stepBefore(former) : l10n.stepRecordBefore(former),
          style: context.type.muted(
            compact ? TextSize.s13 : TextSize.s16,
            weight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _whole(BuildContext context, AppLocalizations l10n) => LinkCard(
    key: const Key('step-scores'),
    icon: Icons.stars,
    label: _wholeScore(l10n, step),
    action: l10n.myScores,
    actionIcon: context.metrics.compact ? Icons.chevron_right : null,
    onPressed: onScores,
  );
}

String _wholeScore(AppLocalizations l10n, RunStep step) {
  final kit = step.run.part?.hand == null;
  return switch (step.before) {
    final before? when kit => l10n.stepWholeKit(shownScore(before)),
    final before? => l10n.stepWholeHands(shownScore(before)),
    null => kit ? l10n.stepWholeKitNone : l10n.stepWholeHandsNone,
  };
}

/// What happened, the start of the piece, and how far its score is now.
class RunStepCard extends StatelessWidget {
  const RunStepCard({super.key, required this.step, required this.steps});

  final SummaryStep step;
  final PracticeSteps steps;

  @override
  Widget build(BuildContext context) =>
      PaperSurface(child: Builder(builder: _content));

  Widget _content(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final side = compact ? 20.0 : 44.0;
    final (title, text) = _words(l10n, compact);
    final partial = step.step.kind == RunStepKind.partial;
    final size = switch ((compact, partial)) {
      (true, true) => TitleSize.s28,
      (true, false) => TitleSize.s34,
      (false, true) => TitleSize.s54,
      (false, false) => TitleSize.s72,
    };
    final sentence = Text(
      text,
      style: context.type.muted(
        compact ? TextSize.s14 : TextSize.s19,
        weight: FontWeight.w500,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: compact ? 18 : 40),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: side),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: heightForText(context, compact ? 36 : 76),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: context.type.title(size, height: 1.05),
                    ),
                  ),
                ),
              ),
              SizedBox(height: compact ? 4 : 12),
              if (compact)
                // On one line: a phone has no height to spare.
                FittedBox(fit: BoxFit.scaleDown, child: sentence)
              else
                sentence,
            ],
          ),
        ),
        SizedBox(height: compact ? 6 : 20),
        Expanded(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 20),
            child: _opening(context),
          ),
        ),
        SizedBox(height: compact ? 10 : 40),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: side),
          child: _StepScore(step.step, steps),
        ),
        SizedBox(height: compact ? 15 : 53),
      ],
    );
  }

  (String, String) _words(AppLocalizations l10n, bool compact) {
    final (:kind, :run, before: _) = step.step;
    final score = shownScore(run.score);
    return switch (kind) {
      RunStepKind.placeFreed => (
        l10n.stepFreed,
        compact
            ? l10n.stepFreedShort(steps.free)
            : l10n.stepFreedText(steps.free),
      ),
      RunStepKind.mastered => (
        l10n.stepMastered,
        compact
            ? l10n.stepMasteredShort(steps.mastered)
            : l10n.stepMasteredText(steps.mastered),
      ),
      RunStepKind.partial => switch (run.part!) {
        (:final hand?, muted: _) => (
          l10n.stepMissingHand(hand == 'left' ? 'right' : 'left'),
          compact
              ? l10n.stepHandsShort(steps.free, score)
              : l10n.stepHandsText(score, steps.free),
        ),
        (hand: _, :final muted) => (
          _missingPieces(l10n, muted),
          compact
              ? l10n.stepKitShort(steps.free, score)
              : l10n.stepKitText(score, steps.free),
        ),
      },
    };
  }

  static String _missingPieces(AppLocalizations l10n, Set<String> muted) {
    if (muted.length != 1) return l10n.stepMissingPieces(muted.length);
    final piece = kitPieceInSentence(l10n, muted.single);
    return l10n.stepMissingPiece(piece.gender, piece.name);
  }

  Widget _opening(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.infinite,
      painter: ExcerptPainter(
        score: step.opening,
        slots: openingSlots(step.opening),
        tokens: context.tokens,
        opening: true,
      ),
    ),
  );
}

/// The measures that show the start of [score]: from the first one with a note,
/// three of them, or fewer when they are full of notes.
List<int> openingSlots(ReplayScore score) {
  const most = 3, notesAtMost = 26;
  if (score.notes.isEmpty) return const [0];
  final counts = <int, int>{};
  for (final note in score.notes) {
    final slot = score.slotOf(note.startMs);
    counts[slot] = (counts[slot] ?? 0) + 1;
  }
  final first = counts.keys.reduce((a, b) => a < b ? a : b);
  final slots = [first];
  var notes = counts[first]!;
  while (slots.length < most && slots.last + 1 < score.slotCount) {
    notes += counts[slots.last + 1] ?? 0;
    if (notes > notesAtMost) break;
    slots.add(slots.last + 1);
  }
  return slots;
}

/// The best score on the whole piece, with the two steps under it.
class _StepScore extends StatelessWidget {
  const _StepScore(this.step, this.steps);

  final RunStep step;
  final PracticeSteps steps;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final tokens = context.tokens;
    final before = step.before;
    final partial = step.kind == RunStepKind.partial;
    final beaten = !partial && before != null && step.run.score > before;
    final best = switch (before) {
      final before? when partial || !beaten => before,
      null when partial => 0.0,
      _ => step.run.score,
    };
    final left = partial
        ? _wholeScore(l10n, step)
        : (beaten ? l10n.stepBefore(shownScore(before)) : null);
    // The step this end of piece is about.
    final reached = step.kind == RunStepKind.mastered
        ? steps.mastered
        : steps.free;
    final size = compact ? TextSize.s13 : TextSize.s16;
    Widget mark(int at, String label) => Align(
      alignment: Alignment(at / 50 - 1, 0),
      child: FractionalTranslation(
        // From where Align puts it to centred on its step.
        translation: Offset(at / 100 - .5, 0),
        child: Text(
          label,
          maxLines: 1,
          style: at == reached
              ? context.type.text(
                  size,
                  weight: FontWeight.w700,
                  color: tokens.accent,
                )
              : context.type.muted(size, weight: FontWeight.w600),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: compact ? 5 : 9,
      children: [
        ScoreBar(
          value: best / 100,
          before: beaten ? before / 100 : null,
          steps: [steps.free / 100, steps.mastered / 100],
          // The words say it: the bar keeps one colour.
          masteredAt: double.infinity,
          height: compact ? 14 : 20,
          behind: tokens.paper,
          semanticLabel: partial
              ? _wholeScore(l10n, step)
              : beaten
              ? l10n.stepBarBeaten(shownScore(before), shownScore(best))
              : l10n.stepBarBest(shownScore(best)),
        ),
        LayoutBuilder(
          builder: (context, box) => SizedBox(
            height: heightForText(context, compact ? 18 : 22),
            child: ExcludeSemantics(
              child: Stack(
                children: [
                  if (left != null)
                    PositionedDirectional(
                      start: 0,
                      top: 0,
                      bottom: 0,
                      // Up to the words under the first step.
                      width: box.maxWidth * (steps.free / 100 - .12),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          left,
                          style: context.type.muted(
                            size,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  mark(steps.free, l10n.stepFreeMark),
                  mark(steps.mastered, l10n.summaryMastered),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// What to do next.
class RunStepBar extends StatelessWidget {
  const RunStepBar({
    super.key,
    required this.step,
    required this.onReplay,
    required this.onSwap,
    required this.onReview,
    required this.onMain,
  });

  final RunStep step;
  final VoidCallback onReplay;
  final VoidCallback onSwap;
  final VoidCallback onReview;
  final VoidCallback onMain;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final partial = step.kind == RunStepKind.partial;
    final (icon, label) = switch (step.kind) {
      RunStepKind.placeFreed => (Icons.add, l10n.homeChoose),
      RunStepKind.mastered => (
        Icons.library_music_outlined,
        compact ? l10n.stepMyPiecesShort : l10n.stepMyPieces,
      ),
      RunStepKind.partial => (
        Icons.play_arrow,
        step.run.part?.hand == null ? l10n.stepPlayKit : l10n.stepPlayHands,
      ),
    };
    final size = compact ? ButtonSize.medium : ButtonSize.large;
    final buttons = [
      TextButton.icon(
        key: Key(partial ? 'step-swap' : 'step-replay'),
        onPressed: partial ? onSwap : onReplay,
        style: TextButton.styleFrom(
          foregroundColor: context.tokens.text,
          iconColor: context.tokens.text,
        ),
        icon: Icon(partial ? Icons.swap_horiz : Icons.replay_rounded),
        label: Text(partial ? l10n.swapExchange : l10n.summaryReplayShort),
      ),
      WideButton(
        width: compact ? 150 : 240,
        child: PageButton(
          key: const Key('step-review'),
          onPressed: onReview,
          size: size,
          label: compact ? l10n.stepReviewShort : l10n.stepReview,
        ),
      ),
      WideButton(
        width: compact ? 178 : 260,
        child: FilledButton.icon(
          key: const Key('step-main'),
          onPressed: onMain,
          icon: Icon(icon),
          label: Text(label),
        ),
      ),
    ];
    return ButtonScale(
      size: size,
      child: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: LayoutBuilder(
          builder: (context, box) => box.maxWidth < 480
              ? OverflowBar(
                  alignment: MainAxisAlignment.end,
                  overflowAlignment: OverflowBarAlignment.end,
                  spacing: 10,
                  overflowSpacing: Gaps.sm,
                  children: buttons,
                )
              // A second line would take the height of the card.
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(spacing: compact ? 10 : 12, children: buttons),
                ),
        ),
      ),
    );
  }
}
