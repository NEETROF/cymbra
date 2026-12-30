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
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../components/buttons.dart';
import '../components/cards.dart';
import '../components/hero_figure.dart';
import '../components/link_card.dart';
import '../components/measure_overview.dart';
import '../components/meter_row.dart';
import '../components/mistake_signs.dart';
import '../components/page_button.dart';
import '../components/panel.dart';
import '../components/points.dart';
import '../components/stroke_timing.dart';
import '../components/verdict_bar.dart';
import '../components/text_height.dart';
import '../l10n/gen/app_localizations.dart';
import '../painters/excerpt_painter.dart';
import '../screens/swap_window.dart';
import '../state/drum_kit.dart';
import '../state/leaderboard.dart';
import '../state/leaderboard_notifier.dart';
import '../state/performance_scoring_core.dart';
import '../state/play_reward_cue.dart';
import '../state/practice_places.dart';
import '../state/post_play_rating_notifier.dart';
import '../state/run_review.dart';
import '../state/session_summary.dart';
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import '../theme/redesign_theme.dart';
import 'kit_parts.dart';
import 'kit_piece_labels.dart';
import 'leaderboard_view.dart';
import 'mistake_replay.dart';
import 'play_reward_listeners.dart';
import 'post_play_rating.dart';
import 'run_part_name.dart';
import 'run_step_view.dart';
import 'run_texts.dart';

/// What the player chose to do from the end-of-piece screen.
enum SummaryAction {
  /// Practise the measures of the outcome.
  practise,

  /// Play the piece again, as it was or at normal speed.
  retry,
  retryAtFullSpeed,

  /// Play it whole, after a run with one hand or part of the kit.
  playWhole,

  /// Leave for the catalogue, the home or the player's scores.
  choosePiece,
  myPieces,
  myScores,
  close,
}

typedef SummaryOutcome = ({SummaryAction action, PracticePassage? passage});

/// How long the score is alone on screen before an announcement covers it.
const Duration kAnnouncementDelay = Duration(seconds: 2);

/// Opens the end-of-piece screen for [result], played on [score], and returns
/// what the player chose. [count] is what the run counts for, and [step] what it
/// changed for its piece, said first (change: add-music-practice-places).
Future<SummaryOutcome> showSessionSummary(
  BuildContext context,
  SessionResult result, {
  required ReplayScore score,
  RunCount? count,
  SummaryStep? step,
}) async {
  final outcome = await Navigator.of(context).push(
    MaterialPageRoute<SummaryOutcome>(
      fullscreenDialog: true,
      // The player must make an explicit choice: the back button does nothing.
      builder: (_) => PopScope(
        canPop: false,
        child: RedesignTheme(
          child: SessionSummaryPage(
            result: result,
            score: score,
            count: count,
            step: step,
          ),
        ),
      ),
    ),
  );
  return outcome ?? (action: SummaryAction.close, passage: null);
}

/// The end of a piece: the score on the left, what to practise on the right.
///
/// What the run changed comes first, with the detail of the run behind a button.
///
/// Drawings: `Refonte-bilan-*`, `Refonte-batterie-bilan-*`, `Refonte-etape-*`,
/// `Refonte-partiel-bilan-*`, `Refonte-batterie-partiel-bilan-*`.
class SessionSummaryPage extends ConsumerStatefulWidget {
  const SessionSummaryPage({
    super.key,
    required this.result,
    required this.score,
    this.count,
    this.step,
  });

  final SessionResult result;
  final ReplayScore score;

  /// By default that of a piece for two hands, or of the whole kit.
  final RunCount? count;
  final SummaryStep? step;

  @override
  ConsumerState<SessionSummaryPage> createState() => _SessionSummaryPageState();
}

class _SessionSummaryPageState extends ConsumerState<SessionSummaryPage> {
  late final RunReview _review = RunReview.of(widget.score, widget.result);
  late PracticePassage? _passage = _review.passage;
  late final Timer _delay;
  bool _announce = false;

  /// The rating is offered once and for all: it must not vanish when answered.
  bool _rating = false;

  late final RunCount _count =
      widget.count ??
      RunCount.of(widget.result, twoHands: !widget.score.isPercussion);

  /// What the run changed, until the player asks for the detail.
  late SummaryStep? _step = widget.step;

  @override
  void initState() {
    super.initState();
    _delay = Timer(kAnnouncementDelay, () => setState(() => _announce = true));
  }

  @override
  void dispose() {
    _delay.cancel();
    super.dispose();
  }

  void _leave(SummaryAction action) => Navigator.of(context).pop((
    action: action,
    passage: action == SummaryAction.practise ? _passage : null,
  ));

  Future<void> _close() async {
    // A phone has no room for the stars: they are asked for on the way out,
    // unless they were already on screen.
    if (context.metrics.compact &&
        _step == null &&
        ref.read(postPlayRatingEligibleProvider)) {
      await showPostPlayRating(context);
      if (!mounted) return;
    }
    _leave(SummaryAction.close);
  }

  /// A second tap on a measure goes back to what the app proposes.
  void _choose(int measure) => setState(() {
    final alone = PracticePassage(measure, measure);
    final proposed = _review.passage;
    _passage = _passage == alone || (proposed?.contains(measure) ?? false)
        ? proposed
        : alone;
  });

  Future<void> _reviewMistakes() async {
    final passage = await showMistakeReplay(
      context,
      _review,
      passage: _passage,
    );
    if (!mounted || passage == null) return;
    _passage = passage;
    _leave(SummaryAction.practise);
  }

  Future<void> _swap(SummaryStep step) async {
    final choice = await askForArriving(context, step.piece);
    if (!mounted || choice == null) return;
    _leave(
      choice == SwapChoice.catalogue
          ? SummaryAction.choosePiece
          : SummaryAction.myPieces,
    );
  }

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final step = _step;
    // Kept alive on a phone, for the question asked on the way out.
    final eligible = ref.watch(postPlayRatingEligibleProvider);
    _rating |= eligible && (!compact || step != null);
    final steps = ref.watch(practiceStepsProvider);
    final column = step == null
        ? _ScoreColumn(
            review: _review,
            count: _count,
            masteredAt: steps.mastered,
            rating: _rating && !compact,
          )
        : RunStepColumn(
            step: step.step,
            rating: _rating ? const PostPlayRatingRow() : null,
            ranking: _Ranking(result: widget.result),
            onScores: () => _leave(SummaryAction.myScores),
          );
    final card = step == null
        ? _PassageCard(
            review: _review,
            passage: _passage,
            onMeasure: _choose,
            onPassage: (passage) => setState(() => _passage = passage),
            onReview: _reviewMistakes,
          )
        : RunStepCard(step: step, steps: steps);
    final bar = step == null
        ? _BottomBar(review: _review, passage: _passage, onAction: _leave)
        : RunStepBar(
            step: step.step,
            onReplay: () => _leave(SummaryAction.retry),
            onSwap: () => unawaited(_swap(step)),
            onReview: () => setState(() => _step = null),
            onMain: () => _leave(switch (step.step.kind) {
              RunStepKind.placeFreed => SummaryAction.choosePiece,
              RunStepKind.mastered => SummaryAction.myPieces,
              RunStepKind.partial => SummaryAction.playWhole,
            }),
          );
    return AnnouncementPresenter(
      ready: _announce,
      child: Material(
        color: context.tokens.background,
        child: SafeArea(
          bottom: false,
          minimum: EdgeInsets.symmetric(horizontal: compact ? 16 : 0),
          child: LayoutBuilder(
            builder: (context, box) {
              final header = _Header(
                result: widget.result,
                percussion: widget.score.isPercussion,
                part: _count.part,
                onClose: _close,
              );
              if (box.maxWidth < (compact ? 640 : 960)) {
                return _stacked(header, column, card, bar);
              }
              final wide = box.maxWidth >= 1400;
              final side = compact ? 0.0 : (wide ? 36.0 : 32.0);
              return Column(
                children: [
                  header,
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(width: compact ? 8 : side + 4),
                        SizedBox(
                          width: compact
                              ? math.min(240, box.maxWidth * .3)
                              : (wide
                                    ? 376
                                    : math.min(360, box.maxWidth * .28)),
                          child: _filled(column),
                        ),
                        SizedBox(width: compact ? 22 : side + 4),
                        Expanded(
                          child: Column(
                            children: [
                              SizedBox(height: compact ? 0 : 16),
                              Expanded(child: card),
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: compact ? 66 : (wide ? 120 : 136),
                                ),
                                child: Padding(
                                  padding: EdgeInsets.only(
                                    bottom: compact ? 8 : (wide ? 0 : 20),
                                  ),
                                  child: bar,
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(width: side),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// As high as the screen, and scrolling when it does not fit.
  static Widget _filled(Widget column) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: box.maxHeight),
        child: column,
      ),
    ),
  );

  /// A narrow window: the score, then the card under it.
  Widget _stacked(Widget header, Widget column, Widget card, Widget bar) =>
      Column(
        children: [
          header,
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(Gaps.xl, 0, Gaps.xl, Gaps.xl),
              children: [
                column,
                const SizedBox(height: Gaps.xl),
                SizedBox(
                  height: heightForText(
                    context,
                    context.metrics.compact ? 320 : 640,
                  ),
                  child: card,
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Gaps.xl,
                vertical: Gaps.md,
              ),
              child: bar,
            ),
          ),
        ],
      );
}

class _Header extends ConsumerWidget {
  const _Header({
    required this.result,
    required this.percussion,
    required this.part,
    required this.onClose,
  });

  final SessionResult result;
  final bool percussion;
  final RunPart? part;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final wide = MediaQuery.widthOf(context) >= 1400;
    final points = ref.watch(playRewardCueProvider.select((s) => s.points));
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: compact ? 54 : (wide ? 76 : 80)),
      child: Padding(
        padding: EdgeInsets.only(
          left: compact ? 0 : 12,
          right: compact ? 0 : 36,
        ),
        child: Row(
          children: [
            Transform.translate(
              offset: Offset(compact ? -2 : 0, 0),
              child: IconButton(
                tooltip: l10n.summaryClose,
                onPressed: onClose,
                icon: const Icon(Icons.close),
              ),
            ),
            SizedBox(width: compact ? 0 : 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      result.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.title(
                        compact ? TitleSize.s16 : TitleSize.s22,
                      ),
                    ),
                  ),
                  Text(
                    l10n.summaryRunInfo(switch (part) {
                      final part? => runPartName(l10n, part),
                      null when percussion => l10n.summaryDrums,
                      null => l10n.summaryHands(result.hands),
                    }, l10n.summaryPercent((result.speed * 100).round())),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.muted(
                      compact ? TextSize.s12 : TextSize.s14,
                      weight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            if (points > 0)
              PointsPill(
                key: const Key('summary-points-cue'),
                label: l10n.playPointsCue(points),
                won: true,
              ),
          ],
        ),
      ),
    );
  }
}

/// The score, what it is made of, the ranking and the rating.
class _ScoreColumn extends StatelessWidget {
  const _ScoreColumn({
    required this.review,
    required this.count,
    required this.masteredAt,
    required this.rating,
  });

  final RunReview review;
  final RunCount count;

  /// Score from which a piece may be mastered.
  final int masteredAt;
  final bool rating;

  @override
  Widget build(BuildContext context) {
    final texts = RunTexts(context);
    final l10n = texts.l10n;
    final compact = context.metrics.compact;
    final result = review.result;
    final percussion = review.score.isPercussion;
    final both = result.freeSyncPct != null && result.waitSyncPct != null;

    // The first thing that is missing, said once the score itself is there.
    final high = shownScore(count.score) >= masteredAt;
    final missing = high ? count.missingToMaster : null;
    final hint = missing == null
        ? null
        : Text(
            l10n.summaryToMaster(texts.percent(masteredAt), missing),
            style: context.type.text(
              compact ? TextSize.s12 : TextSize.s15,
              weight: FontWeight.w600,
              color: context.tokens.accent,
            ),
          );

    final figures = [
      (l10n.summaryTiming, result.timing),
      (
        percussion ? l10n.summaryCorrectStrokes : l10n.summaryCorrect,
        result.correctness,
      ),
      if (result.sustain case final sustain?) (l10n.summarySustain, sustain),
    ];
    final figureRow = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Gaps.sm,
      children: [
        for (final (label, value) in figures)
          Expanded(
            flex: label == l10n.summaryCorrect ? 5 : 4,
            child: FigureLabel(
              figure: texts.percent(value * 100),
              label: label,
            ),
          ),
      ],
    );

    final top = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: compact ? 1 : 12),
        Transform.translate(
          offset: Offset(compact ? 0 : -2, 0),
          child: HeroFigure(text: texts.percent(result.overallSyncPct)),
        ),
        SizedBox(height: compact ? 3 : 8),
        SizedBox(
          height: heightForText(context, compact ? 21 : 30),
          child: high && missing == null
              ? Text(
                  l10n.summaryMastered,
                  style: context.type.title(
                    compact ? TitleSize.s15 : TitleSize.s22,
                    color: context.tokens.success,
                  ),
                )
              : null,
        ),
        SizedBox(height: compact ? 13 : 32),
        _verdicts(l10n),
        if (compact)
          ..._phoneFigures(texts, figureRow, both: both)
        else if (both)
          ..._bothFigures(texts, figureRow, hint)
        else
          ..._meters(texts, figures, hint),
      ],
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: compact
          ? MainAxisAlignment.spaceBetween
          : MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: compact ? 0 : 560),
          child: top,
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (compact) const SizedBox(height: Gaps.sm),
            _Ranking(result: result),
            if (compact)
              // Under the ranking, level with the buttons.
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Align(
                  alignment: const Alignment(-1, -.4),
                  child: hint ?? const SizedBox.shrink(),
                ),
              )
            else ...[
              const SizedBox(height: 26),
              // The room of the stars, kept: the rest does not move.
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 104),
                child: rating
                    ? const PostPlayRatingRow()
                    : const SizedBox.shrink(),
              ),
            ],
          ],
        ),
      ],
    );
  }

  List<Widget> _phoneFigures(
    RunTexts texts,
    Widget figures, {
    required bool both,
  }) => [
    const SizedBox(height: 11),
    figures,
    if (both) ...[const SizedBox(height: 7), _partialScores(texts)],
  ];

  /// A run partly played with the waiting has a score for each part.
  List<Widget> _bothFigures(RunTexts texts, Widget figures, Widget? hint) => [
    const SizedBox(height: 38),
    _partialScores(texts),
    const SizedBox(height: 17),
    ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 20),
      child: hint,
    ),
    const SizedBox(height: 17),
    figures,
  ];

  List<Widget> _meters(
    RunTexts texts,
    List<(String, double)> figures,
    Widget? hint,
  ) {
    // The detail under a bar takes part of the gap.
    double gapAfter(int i) {
      if (review.score.isPercussion) return 20;
      return _noteOf(i, texts) == null ? 14 : 9;
    }

    return [
      const SizedBox(height: 45),
      for (final (i, (label, value)) in figures.indexed) ...[
        if (i > 0) SizedBox(height: gapAfter(i - 1)),
        MeterRow(
          label: label,
          value: value,
          text: texts.percent(value * 100),
          note: _noteOf(i, texts),
        ),
      ],
      if (hint != null) ...[const SizedBox(height: 28), hint],
    ];
  }

  /// The average distance under the timing; the extra strokes of a drum part
  /// under the correct ones.
  String? _noteOf(int index, RunTexts texts) {
    final l10n = texts.l10n;
    final result = review.result;
    final percussion = review.score.isPercussion;
    if (index == 0) {
      // On a kit each piece has its own, on the card.
      if (percussion && result.avgFreeOffsetMs != null) return null;
      if (result.avgFreeOffsetMs case final ms?) {
        return l10n.summaryAverage(ms.abs().round(), texts.side(ms));
      }
      if (result.avgReactionMs case final ms?) {
        return l10n.summaryAvgReaction(ms.round());
      }
    }
    return percussion && index == 1 && result.wrongNotes > 0
        ? l10n.summaryExtraStrokes(result.wrongNotes)
        : null;
  }

  Widget _verdicts(AppLocalizations l10n) {
    final form = review.score.isPercussion ? 'kit' : 'note';
    int count(TimingVerdict verdict) =>
        review.result.verdictCounts[verdict] ?? 0;
    final early = count(TimingVerdict.early);
    final late = count(TimingVerdict.late);
    final off = early + late;
    return VerdictBar(
      perfect: (
        count(TimingVerdict.perfect),
        l10n.summaryPerfect(form, count(TimingVerdict.perfect)),
      ),
      good: (
        count(TimingVerdict.good),
        l10n.summaryGood(form, count(TimingVerdict.good)),
      ),
      off: (
        off,
        review.score.isPercussion || (early > 0 && late > 0)
            ? l10n.summaryOff(form, off)
            : (early > 0 ? l10n.summaryEarly : l10n.summaryLate),
      ),
      missed: (
        count(TimingVerdict.missed),
        l10n.summaryMissed(form, count(TimingVerdict.missed)),
      ),
    );
  }

  Widget _partialScores(RunTexts texts) {
    final l10n = texts.l10n;
    final result = review.result;
    String? where({required bool wait}) {
      final played = review.measuresPlayed(wait: wait);
      return played == null
          ? null
          : l10n.summaryMeasuresShort(played.first + 1, played.last + 1);
    }

    return Row(
      children: [
        Expanded(
          child: PartialScoreTile(
            label: l10n.summaryWithoutWait,
            score: texts.percent(result.freeSyncPct!),
            where: where(wait: false),
            detail: switch (result.avgFreeOffsetMs) {
              final ms? => texts.tendency(ms),
              null => null,
            },
          ),
        ),
        Builder(
          builder: (context) =>
              SizedBox(width: context.metrics.compact ? 8 : 12),
        ),
        Expanded(
          child: PartialScoreTile(
            label: l10n.summaryWithWait,
            score: texts.percent(result.waitSyncPct!),
            where: where(wait: true),
            detail: switch (result.avgReactionMs) {
              final ms? => l10n.summaryAvgReaction(ms.round()),
              null => null,
            },
          ),
        ),
      ],
    );
  }
}

/// The player's rank on the board of this run, and the way to it (change:
/// add-play-leaderboards). The board refreshes itself once the run reaches the
/// server.
class _Ranking extends ConsumerWidget {
  const _Ranking({required this.result});

  final SessionResult result;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final mode = result.freeSyncPct != null
        ? LeaderboardMode.tempo
        : LeaderboardMode.reaction;
    // Nothing was scored: no board to compare with.
    if (result.freeSyncPct == null && result.waitSyncPct == null) {
      return const SizedBox.shrink();
    }
    final board = ref
        .watch(leaderboardProvider(result.pieceId, mode))
        .valueOrNull;
    return LinkCard(
      icon: Icons.emoji_events_outlined,
      label: switch (board?.own) {
        final own? => l10n.summaryRank(own.rank, board!.total),
        null => '',
      },
      action: context.metrics.compact
          ? l10n.leaderboardTitle
          : l10n.leaderboardOpenFull,
      onPressed: () => showLeaderboard(
        context,
        scoreId: result.pieceId,
        title: result.title,
        initialMode: mode,
      ),
    );
  }
}

/// The measures to practise, on paper.
class _PassageCard extends StatelessWidget {
  const _PassageCard({
    required this.review,
    required this.passage,
    required this.onMeasure,
    required this.onPassage,
    required this.onReview,
  });

  final RunReview review;
  final PracticePassage? passage;
  final ValueChanged<int> onMeasure;
  final ValueChanged<PracticePassage> onPassage;
  final VoidCallback onReview;

  bool get _kit => review.score.isPercussion;

  @override
  Widget build(BuildContext context) => PaperSurface(
    child: Builder(
      builder: (context) => LayoutBuilder(
        builder: (context, box) => _content(context, box.maxHeight),
      ),
    ),
  );

  Widget _content(BuildContext context, double height) {
    final texts = RunTexts(context);
    final l10n = texts.l10n;
    final compact = context.metrics.compact;
    final margin = EdgeInsets.symmetric(horizontal: compact ? 16 : 28);
    final timing = _timing(texts);
    final cells = _kit && review.score.measureCount <= MeasureOverview.maxCells;
    final free = review.measuresPlayed(wait: false);
    final wait = review.measuresPlayed(wait: true);
    final subtitle = _under(texts, compact: compact, timed: timing != null);
    final (int, int)? selected = switch (passage) {
      final p? => (p.first, p.last),
      null => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: compact ? 3 : 20),
        Padding(
          padding: EdgeInsets.only(left: margin.left, right: compact ? 8 : 28),
          child: _heading(
            context,
            l10n,
            title: _title(texts, timing),
            subtitle: compact && timing != null ? null : subtitle,
          ),
        ),
        if (timing != null)
          Padding(
            padding: margin.copyWith(top: compact ? 0 : 14),
            child: StrokeTiming(
              rows: timing,
              measures: compact ? subtitle : null,
              early: l10n.markEarly,
              onBeat: l10n.timingOnBeat,
              late: l10n.markLate,
              perfectMs: ScoringWindows.freePerfectMs,
              goodMs: ScoringWindows.freeGoodMs,
              rangeMs: ScoringWindows.freeBindMs,
              maxHeight: compact
                  ? height - heightForText(context, 98)
                  : height * .365,
            ),
          ),
        if (timing == null || !compact)
          Expanded(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                compact ? 8 : 14,
                compact ? 0 : 8,
                compact ? 8 : 14,
                compact ? 2 : 8,
              ),
              child: _excerpt(context, texts),
            ),
          )
        else
          const Spacer(),
        if (!compact)
          Padding(padding: margin, child: _measuresRow(context, texts, cells)),
        Padding(
          padding: margin,
          child: MeasureOverview(
            notes: review.notesByMeasure,
            redo: review.redoByMeasure,
            semanticLabel: _overviewLabel(texts),
            selected: selected,
            shaded: free == null || wait == null
                ? null
                : (wait.first, wait.last),
            cells: cells,
            height: _overviewHeight(compact, cells, height),
            onSelected: onMeasure,
          ),
        ),
        SizedBox(height: compact ? 0 : 4),
      ],
    );
  }

  /// The line under the title, or under the timing on a phone.
  String? _under(RunTexts texts, {required bool compact, required bool timed}) {
    final l10n = texts.l10n;
    if (!timed) return compact ? null : _subtitle(texts);
    final free = review.measuresPlayed(wait: false);
    if (free == null || review.measuresPlayed(wait: true) == null) return null;
    return compact
        ? l10n.measuresFromTo(free.first + 1, free.last + 1)
        : l10n.summaryPlayedWithoutWait(free.first + 1, free.last + 1);
  }

  Widget _heading(
    BuildContext context,
    AppLocalizations l10n, {
    required String title,
    required String? subtitle,
  }) {
    final compact = context.metrics.compact;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(top: compact ? 10 : 3),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    maxLines: compact ? 1 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.title(
                      compact ? TitleSize.s18 : TitleSize.s30,
                    ),
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle,
                    style: context.type.muted(
                      compact ? TextSize.s12 : TextSize.s16,
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: Gaps.sm),
        if (compact)
          IconButton(
            tooltip: l10n.summaryListenAgain,
            onPressed: onReview,
            icon: Icon(Icons.play_arrow_rounded, color: context.tokens.accent),
          )
        else
          ButtonScale(
            size: ButtonSize.small,
            child: ElevatedButton.icon(
              onPressed: onReview,
              icon: const Icon(Icons.play_arrow_rounded),
              label: Text(l10n.summaryListenAgain),
            ),
          ),
      ],
    );
  }

  Widget _measuresRow(BuildContext context, RunTexts texts, bool cells) =>
      SizedBox(
        height: heightForText(context, cells ? 32 : 52),
        // In a narrow window the chips slide rather than overflow.
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            reverse: true,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: box.maxWidth),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _measuresHeading(context, texts.l10n, cells),
                  if (!cells) Row(children: _chips(texts)),
                ],
              ),
            ),
          ),
        ),
      );

  static double _overviewHeight(bool compact, bool cells, double height) {
    if (compact) return cells ? 26 : 34;
    final tall = height > 720;
    return cells ? (tall ? 50 : 40) : (tall ? 74 : 58);
  }

  Widget _measuresHeading(
    BuildContext context,
    AppLocalizations l10n,
    bool cells,
  ) {
    final all = l10n.summaryAllMeasures(review.score.measureCount);
    return Text(
      cells ? l10n.summaryAllMeasuresRedo(all, 'strokes') : all,
      style: context.type.text(TextSize.s16, weight: FontWeight.w600),
    );
  }

  List<Widget> _chips(RunTexts texts) {
    final proposed = review.passage;
    final others = review.otherMeasures();
    final chosen = passage;
    // A measure chosen on the bars has its chip too.
    if (chosen != null &&
        chosen != proposed &&
        !others.contains(chosen.first)) {
      if (others.length > 1) others.removeLast();
      others.add(chosen.first);
    }
    int redo(PracticePassage p) {
      var count = 0;
      for (var m = p.first; m <= p.last; m++) {
        count += review.redoByMeasure[m];
      }
      return count;
    }

    return [
      for (final p in [
        ?proposed,
        for (final m in others) PracticePassage(m, m),
      ])
        Padding(
          padding: const EdgeInsets.only(left: Gaps.sm),
          child: MeasureChip(
            label: texts.measures(p),
            count: redo(p),
            selected: p == passage,
            onPressed: () => onPassage(p),
          ),
        ),
    ];
  }

  Widget _excerpt(BuildContext context, RunTexts texts) {
    final slots = review.slotsFor(passage);
    final shown = {for (final slot in slots) review.score.measureOfSlot(slot)};
    return Semantics(
      image: true,
      label: [
        texts.measures(PracticePassage(shown.first, shown.last)),
        texts.details(review.redoIn(PracticePassage(shown.first, shown.last))),
      ].where((s) => s.isNotEmpty).join(', '),
      child: CustomPaint(
        size: Size.infinite,
        painter: ExcerptPainter(
          score: review.score,
          slots: slots,
          tokens: context.tokens,
          marks: review.marks,
        ),
      ),
    );
  }

  String _title(RunTexts texts, List<StrokeTimingRow>? timing) {
    final l10n = texts.l10n;
    if (review.redoCount == 0) return l10n.summaryNoMistake;
    final chosen = passage;
    if (chosen == null) return l10n.summaryNothingToPractise;
    final worst = chosen == review.passage ? _worstPiece() : null;
    if (timing != null && worst != null) {
      final name = kitPieceLabelOf(l10n, worst.pieceId);
      return l10n.summaryPieceOffBeat(
        name.toLowerCase(),
        texts.side(worst.averageMs),
        texts.kitForm(worst.pieceId),
      );
    }
    return chosen.first == chosen.last
        ? l10n.summaryPractiseOne(chosen.first + 1)
        : l10n.summaryPractisePair(chosen.first + 1, chosen.last + 1);
  }

  String _subtitle(RunTexts texts) {
    final l10n = texts.l10n;
    if (review.redoCount == 0) return l10n.summaryAllRight(review.noteCount);
    final chosen = passage;
    final redo = review.redoIn(chosen);
    final written = redo.written.values.fold(0, (a, b) => a + b);
    final details = texts.details(redo);
    if (chosen == null) {
      return l10n.summaryFewMistakes(
        written + redo.excess,
        review.noteCount,
        details,
      );
    }
    // Notes played in excess are not among those of the passage.
    return redo.excess > 0
        ? l10n.summaryRedo(written + redo.excess, details)
        : l10n.summaryRedoOf(written, review.notesIn(chosen), details);
  }

  String _overviewLabel(RunTexts texts) {
    final l10n = texts.l10n;
    return [
      l10n.summaryAllMeasuresRedo(
        l10n.summaryAllMeasures(review.score.measureCount),
        _kit ? 'strokes' : (review.allSlow ? 'slow' : 'notes'),
      ),
      for (final (i, count) in review.redoByMeasure.indexed)
        if (count > 0) l10n.summaryRedoInMeasure(i + 1, count),
    ].join(', ');
  }

  // --- The strokes of a drum part -------------------------------------------

  static const _pieceOrder = [
    kOpenHiHatPieceId,
    'kitPieceHiHat',
    kRideBellPieceId,
    'kitPieceRide',
    'kitPieceCrash',
    'kitPieceCrash2',
    'kitPieceSplash',
    'kitPieceChina',
    'kitPieceSnare',
    kCrossStickPieceId,
    'kitPieceTomHigh',
    'kitPieceTomHiMid',
    'kitPieceTomLowMid',
    'kitPieceTomLow',
    'kitPieceTomFloorHigh',
    'kitPieceTomFloorLow',
    kKickPieceId,
    kPedalHiHatPieceId,
  ];

  /// The piece that is the furthest from the beat, when one is.
  PieceTiming? _worstPiece() {
    PieceTiming? worst;
    for (final piece in review.timingByPiece(drumPieceIdOf)) {
      if (!piece.isHabit) continue;
      if (worst == null || piece.averageMs.abs() > worst.averageMs.abs()) {
        worst = piece;
      }
    }
    return worst;
  }

  /// Null on a keyboard, and when the whole run waited for the player: there is
  /// no distance to the beat then.
  List<StrokeTimingRow>? _timing(RunTexts texts) {
    if (!_kit) return null;
    final l10n = texts.l10n;
    final pieces = review.timingByPiece(drumPieceIdOf);
    if (pieces.isEmpty) return null;
    int rank(PieceTiming piece) {
      final at = _pieceOrder.indexOf(piece.pieceId);
      return at < 0 ? _pieceOrder.length : at;
    }

    pieces.sort((a, b) => rank(a).compareTo(rank(b)));
    return [
      for (final piece in pieces)
        (
          shape: kitPieceShapeOf(piece.pieceId),
          name: kitPieceLabelOf(l10n, piece.pieceId),
          offsets: piece.offsets,
          off: piece.isOff || piece.offsets.isEmpty,
          feet:
              piece.pieceId == kKickPieceId ||
              piece.pieceId == kPedalHiHatPieceId,
          verdict: piece.offsets.isEmpty
              ? ''
              : (piece.isOff
                    ? texts.tendency(piece.averageMs)
                    : l10n.timingWellPlaced),
          detail: piece.missed == 0
              ? l10n.strokesPlayedOf(piece.total, piece.total)
              : l10n.strokesMissedOf(piece.missed, piece.total),
        ),
    ];
  }
}

/// What the signs mean, then what to do now.
class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.review,
    required this.passage,
    required this.onAction,
  });

  final RunReview review;
  final PracticePassage? passage;
  final ValueChanged<SummaryAction> onAction;

  @override
  Widget build(BuildContext context) {
    final texts = RunTexts(context);
    final l10n = texts.l10n;
    final compact = context.metrics.compact;
    final kit = review.score.isPercussion;
    final form = kit ? 'kit' : 'note';
    final chosen = passage;
    final slow = review.result.speed < .995;
    final buttons = [
      if (chosen != null) ...[
        PageButton(
          key: const Key('summary-retry'),
          onPressed: () => onAction(SummaryAction.retry),
          icon: Icons.replay_rounded,
          size: compact ? ButtonSize.medium : ButtonSize.large,
          label: compact ? l10n.summaryReplayShort : l10n.summaryReplayAll,
        ),
        WideButton(
          width: compact ? 186 : 250,
          child: FilledButton.icon(
            key: const Key('summary-practise'),
            onPressed: () => onAction(SummaryAction.practise),
            icon: const Icon(Icons.repeat_rounded),
            label: Text(
              compact || kit ? texts.practise(chosen) : l10n.summaryPractise,
            ),
          ),
        ),
      ] else
        WideButton(
          width: compact ? 186 : 210,
          child: FilledButton.icon(
            key: const Key('summary-retry'),
            onPressed: () => onAction(
              slow ? SummaryAction.retryAtFullSpeed : SummaryAction.retry,
            ),
            icon: const Icon(Icons.replay_rounded),
            label: Text(
              slow
                  ? l10n.summaryReplayFullSpeed(texts.percent(100))
                  : l10n.summaryReplayAll,
            ),
          ),
        ),
    ];
    final early = review.mistakes.any((m) => m.kind == MistakeKind.early);
    final Widget legend;
    if (review.redoCount == 0) {
      legend = const SizedBox.shrink();
    } else if (kit && compact) {
      legend = Text(
        l10n.summaryStrokesByMeasure,
        style: context.type.muted(TextSize.s13, weight: FontWeight.w500),
      );
    } else {
      legend = MistakeLegend(
        entries: [
          (MistakeKind.missed, l10n.markMissed(form)),
          if (kit || early) (MistakeKind.early, l10n.markEarly),
          (MistakeKind.late, l10n.markLate),
        ],
      );
    }
    return ButtonScale(
      size: compact ? ButtonSize.medium : ButtonSize.large,
      child: LayoutBuilder(
        builder: (context, box) {
          if (box.maxWidth < 480) {
            return OverflowBar(
              alignment: MainAxisAlignment.end,
              overflowAlignment: OverflowBarAlignment.end,
              spacing: Gaps.md,
              overflowSpacing: Gaps.sm,
              children: buttons,
            );
          }
          return Row(
            children: [
              SizedBox(width: compact ? 2 : 5),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: legend,
                ),
              ),
              for (final button in buttons)
                Padding(
                  padding: EdgeInsets.only(left: compact ? 10 : 14),
                  child: button,
                ),
            ],
          );
        },
      ),
    );
  }
}
