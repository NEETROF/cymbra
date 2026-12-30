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

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../components/buttons.dart';
import '../components/chips.dart';
import '../components/choice_menu.dart';
import '../components/faded_bottom.dart';
import '../components/opening_staff.dart';
import '../components/page_frame.dart';
import '../components/round_button.dart';
import '../components/score_curve.dart';
import '../components/score_panel.dart';
import '../components/score_rows.dart';
import '../components/state_panels.dart';
import '../components/waiting_pill.dart';
import '../l10n/gen/app_localizations.dart';
import '../state/app_area.dart';
import '../state/now_provider.dart';
import '../state/home_pieces.dart';
import '../state/instrument_context.dart';
import '../state/points_movement.dart' show shortDay;
import '../state/practice_places.dart';
import '../state/recent_pieces.dart';
import '../state/session_notifier.dart';
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import '../theme/redesign_theme.dart';
import '../widgets/leaderboard_view.dart';
import '../widgets/run_part_name.dart';
import 'open_area.dart';
import 'open_score.dart';

/// Opens the scores beside the menu.
void openMyScores(BuildContext context) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(builder: (_) => const MyScoresScreen()));

/// Every piece played on the current instrument, by group, and how the score of
/// one of them came (change: add-music-practice-places).
///
/// Drawings: `Refonte-scores-*`, `Refonte-batterie-scores-*`.
class MyScoresScreen extends StatelessWidget {
  const MyScoresScreen({super.key});

  @override
  Widget build(BuildContext context) => const RedesignTheme(child: _Page());
}

enum _Order { latest, best, title }

/// What a piece is listed with: its best on the whole piece, else on a part.
int _scoreOf(PlayedPiece piece) =>
    shownScore(piece.best ?? piece.partBest!.score);

class _Page extends ConsumerStatefulWidget {
  const _Page();

  @override
  ConsumerState<_Page> createState() => _PageState();
}

class _PageState extends ConsumerState<_Page> {
  /// Null for all of them.
  PieceGroup? _group;
  _Order _order = _Order.latest;

  /// The piece in detail; the first of the list until one is chosen.
  String? _chosen;

  /// What the filters need beside the title, on a phone.
  static const _besideTitle = 710.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final played = ref.watch(recentPiecesOfInstrumentProvider).valueOrNull;
    if (played == null) {
      return PageFrame(
        title: l10n.myScores,
        child: const Center(child: CircularProgressIndicator()),
      );
    }
    final scored = [
      for (final p in played)
        if (p.best != null || p.partBest != null) p,
    ];
    if (scored.isEmpty) return _empty(context);

    final steps = ref.watch(practiceStepsProvider);
    final groups = {
      for (final group in PieceGroup.values)
        group: _sorted([
          for (final p in scored)
            if (groupOf(p, steps) == group) p,
        ]),
    };
    final shown = {
      for (final MapEntry(:key, :value) in groups.entries)
        if (value.isNotEmpty && (_group == null || _group == key)) key: value,
    };
    final visible = shown.values.expand((pieces) => pieces).toList();
    final selected =
        visible.where((p) => p.entry.id == _chosen).firstOrNull ??
        visible.firstOrNull;
    final compact = context.metrics.compact;
    final filters = _filters(context, groups, scored.length);
    return LayoutBuilder(
      builder: (context, page) {
        final beside = compact && page.maxWidth >= _besideTitle;
        return PageFrame(
          title: l10n.myScores,
          contentTop: context.byFormat(
            phone: beside ? 66 : 64,
            tablet: 86,
            desktop: 94,
          ),
          trailing: beside ? Row(spacing: Gaps.sm, children: filters) : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!beside) ...[
                Row(
                  spacing: Gaps.md,
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          spacing: compact ? 8 : 10,
                          children: filters,
                        ),
                      ),
                    ),
                    if (!compact) _orders(l10n),
                  ],
                ),
                SizedBox(height: compact ? Gaps.sm : 18),
              ],
              Expanded(child: _content(context, shown, selected, steps)),
            ],
          ),
        );
      },
    );
  }

  Widget _empty(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PageFrame(
      title: l10n.myScores,
      contentTop: context.byFormat(phone: 66, tablet: 104, desktop: 112),
      child: Padding(
        padding: EdgeInsets.only(bottom: PageFrame.bottomOf(context)),
        child: EmptyState(
          title: l10n.scoresEmpty,
          text: l10n.scoresEmptyText,
          actions: [
            FilledButton.icon(
              onPressed: () =>
                  unawaited(goToArea(context, ref, AppArea.catalogue)),
              icon: const Icon(Icons.search),
              label: Text(l10n.homeChoose),
            ),
          ],
        ),
      ),
    );
  }

  List<PlayedPiece> _sorted(List<PlayedPiece> pieces) {
    final l10n = AppLocalizations.of(context);
    return switch (_order) {
      _Order.latest => pieces,
      _Order.best => pieces..sort((a, b) => _scoreOf(b) - _scoreOf(a)),
      _Order.title =>
        pieces..sort(
          (a, b) => a.entry
              .displayTitle(l10n)
              .toLowerCase()
              .compareTo(b.entry.displayTitle(l10n).toLowerCase()),
        ),
    };
  }

  List<Widget> _filters(
    BuildContext context,
    Map<PieceGroup, List<PlayedPiece>> groups,
    int count,
  ) {
    final l10n = AppLocalizations.of(context);
    Widget pill(String label, PieceGroup? group, int count) => FilterPill(
      key: Key('scores-${group?.name ?? 'all'}'),
      label: label,
      count: count,
      selected: _group == group,
      onPressed: () => setState(() => _group = group),
    );
    return [
      pill(l10n.homeAll, null, count),
      for (final MapEntry(:key, :value) in groups.entries)
        pill(
          switch (key) {
            PieceGroup.inProgress => l10n.scoresInProgress,
            PieceGroup.toPolish => l10n.scoresToPolish,
            PieceGroup.setAside when context.metrics.compact =>
              l10n.scoresSetAsideShort,
            PieceGroup.setAside => l10n.scoresSetAside,
            PieceGroup.mastered => l10n.scoresMastered,
          },
          key,
          value.length,
        ),
    ];
  }

  Widget _orders(AppLocalizations l10n) => ChoiceMenu<_Order>(
    quiet: true,
    semanticLabel: l10n.scoresSort,
    selected: _order,
    onSelected: (order) => setState(() => _order = order),
    choices: [
      (value: _Order.latest, label: l10n.scoresSortLatest, detail: null),
      (value: _Order.best, label: l10n.scoresSortBest, detail: null),
      (value: _Order.title, label: l10n.scoresSortTitle, detail: null),
    ],
  );

  Widget _content(
    BuildContext context,
    Map<PieceGroup, List<PlayedPiece>> shown,
    PlayedPiece? selected,
    PracticeSteps steps,
  ) {
    final compact = context.metrics.compact;
    final bottom = PageFrame.bottomOf(context);
    final offline =
        ref.watch(unreachablePiecesProvider).valueOrNull ?? const <String>{};
    final rows = [
      for (final MapEntry(:key, :value) in shown.entries) ...[
        _header(context, key, steps),
        for (final piece in value)
          _row(
            context,
            piece,
            steps,
            selected: piece == selected,
            offline: offline.contains(piece.entry.id),
          ),
        SizedBox(height: compact ? 6 : 12),
      ],
    ];
    final panel = selected == null
        ? null
        : _Detail(
            // From its beginning for each piece.
            key: ValueKey(selected.entry.id),
            piece: selected,
            steps: steps,
            offline: offline.contains(selected.entry.id),
          );
    final panelWidth = compact ? 304.0 : 372.0;
    return LayoutBuilder(
      builder: (context, box) {
        // A narrow window has no room for both side by side.
        if (box.maxWidth < panelWidth * 2 - 20) {
          return ListView(
            padding: EdgeInsets.only(bottom: bottom),
            children: [
              if (panel != null) ...[
                SizedBox(height: compact ? 330 : 600, child: panel),
                const SizedBox(height: Gaps.lg),
              ],
              ...rows,
            ],
          );
        }
        final list = ListView(
          padding: EdgeInsets.only(bottom: bottom),
          children: rows,
        );
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: compact ? 12 : 24,
          children: [
            Expanded(child: compact ? FadedBottom(child: list) : list),
            if (panel != null)
              Padding(
                padding: EdgeInsets.only(bottom: bottom),
                child: SizedBox(width: panelWidth, child: panel),
              ),
          ],
        );
      },
    );
  }

  Widget _header(BuildContext context, PieceGroup group, PracticeSteps steps) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    return switch (group) {
      PieceGroup.inProgress => ScoreGroupHeader(
        title: l10n.scoresInProgress,
        hint: compact
            ? l10n.scoresPlaceAtShort(steps.free)
            : l10n.scoresPlaceAt(steps.free),
      ),
      PieceGroup.toPolish => ScoreGroupHeader(
        title: l10n.scoresToPolish,
        hint: compact
            ? l10n.scoresPolishToShort(steps.mastered)
            : l10n.scoresPolishTo(steps.mastered),
      ),
      PieceGroup.setAside => ScoreGroupHeader(
        title: l10n.scoresSetAside,
        hint: compact ? l10n.scoresKeptShort : l10n.scoresKept,
      ),
      PieceGroup.mastered => ScoreGroupHeader(title: l10n.scoresMastered),
    };
  }

  Widget _row(
    BuildContext context,
    PlayedPiece piece,
    PracticeSteps steps, {
    required bool selected,
    required bool offline,
  }) {
    final l10n = AppLocalizations.of(context);
    final entry = piece.entry;
    final score = _scoreOf(piece);
    final title = entry.displayTitle(l10n);
    final part = piece.best == null ? piece.partBest!.part : null;
    final partName = part == null ? null : runPartName(l10n, part);
    final day = shortDay(l10n, piece.playedAt, ref.watch(nowFnProvider)());
    final tries = piece.tryCount == 0 ? null : l10n.scoresTries(piece.tryCount);
    return ScoreRow(
      key: Key('score-${entry.id}'),
      openingNotes: entry.openingNotes,
      drums: piece.instrument == AppInstrument.drums,
      timeSignature: entry.timeSig,
      title: title,
      subtitle: entry.displayComposer(l10n),
      score: score,
      scoreLabel: l10n.homeScore(score),
      steps: [steps.free, steps.mastered],
      mastered: piece.mastered ? l10n.summaryMastered : null,
      part: partName == null
          ? null
          : (
              name: partName,
              color: part!.hand == 'right'
                  ? context.tokens.rightHand
                  : context.tokens.leftHand,
            ),
      day: day,
      tries: tries,
      network: offline ? l10n.homeWithNetwork : null,
      selected: selected,
      semanticLabel: [
        title,
        partName == null
            ? l10n.homeScoreSpoken(score)
            : l10n.homePartScore(partName, score),
        if (piece.mastered) l10n.summaryMastered,
        day,
        ?tries,
        if (offline) l10n.homeWithNetwork,
      ].join(', '),
      onTap: () => setState(() => _chosen = entry.id),
    );
  }
}

/// The piece chosen in the list.
class _Detail extends ConsumerWidget {
  const _Detail({
    super.key,
    required this.piece,
    required this.steps,
    required this.offline,
  });

  final PlayedPiece piece;
  final PracticeSteps steps;

  /// Whether it cannot be opened for now.
  final bool offline;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final entry = piece.entry;
    final score = _scoreOf(piece);
    final part = piece.best == null ? piece.partBest!.part : null;
    final drums = piece.instrument == AppInstrument.drums;
    return ScorePanel(
      openingNotes: entry.openingNotes,
      drums: drums,
      timeSignature: entry.timeSig,
      title: entry.displayTitle(l10n),
      subtitle: entry.displayComposer(l10n),
      score: l10n.homeScore(score),
      scoreTitle: part == null ? l10n.scoresBest : runPartName(l10n, part),
      scoreText: _missing(l10n, score, part, compact: compact),
      curve: piece.tries.isEmpty ? null : _curve(context, ref),
      main: _play(context, ref),
      secondary: _ranking(context, ref),
    );
  }

  String _missing(
    AppLocalizations l10n,
    int score,
    RunPart? part, {
    required bool compact,
  }) {
    if (piece.mastered) return l10n.summaryMastered;
    if (part != null) {
      return part.hand == null
          ? l10n.homeWholeKit(steps.free)
          : l10n.homeWholeHands(steps.free);
    }
    final left = steps.mastered - score;
    // High enough, but slower, or waiting for the player.
    if (left <= 0) {
      return l10n.summaryToMaster(l10n.homeScore(steps.mastered), 'speed');
    }
    return compact ? l10n.scoresToMasterShort(left) : l10n.scoresToMaster(left);
  }

  Widget _curve(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final tries = piece.tries;
    final shown = tries.length;
    final count = piece.wholeTryCount;
    final scores = [for (final t in tries) shownScore(t.score)];
    String label({required bool short}) => switch (count) {
      <= 1 => l10n.scoresFirstTry,
      _ when count <= shown => l10n.scoresYourTries(count),
      _ when short => l10n.scoresLastTriesShort(shown, count),
      _ => l10n.scoresLastTries(shown, count),
    };
    return ScoreCurve(
      scores: scores,
      steps: [steps.mastered, steps.free],
      stepLabel: l10n.homeScore,
      label: label(short: context.metrics.compact),
      last: shortDay(l10n, tries.last.at, ref.watch(nowFnProvider)()),
      semanticLabel: l10n.scoresCurveSpoken(
        label(short: false),
        scores.map(l10n.homeScore).join(', '),
      ),
    );
  }

  Widget _play(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    if (offline) {
      return WaitingPill(
        height: (compact ? ButtonSize.small : ButtonSize.large)
            .of(context.metrics)
            .$1,
        padding: Gaps.md,
        gap: Gaps.sm,
        background: context.tokens.raised,
        icon: Icon(
          Icons.wifi_off,
          size: compact ? 18 : 22,
          color: context.tokens.leftHand,
        ),
        label: Text(
          l10n.homeWhenBackOnline,
          style: context.type.text(
            compact ? TextSize.s14 : TextSize.s17,
            weight: FontWeight.w600,
          ),
        ),
      );
    }
    return ButtonScale(
      size: compact ? ButtonSize.small : ButtonSize.large,
      child: FilledButton.icon(
        key: const Key('scores-play'),
        onPressed: () => unawaited(
          openScore(
            context,
            ref,
            piece.entry,
            onBrowse: ({required mine}) =>
                browseCatalogue(context, ref, mine: mine),
          ),
        ),
        icon: const Icon(Icons.play_arrow),
        label: Text(l10n.summaryReplayShort),
      ),
    );
  }

  /// Only for a piece of the catalogue, and with an account.
  Widget? _ranking(BuildContext context, WidgetRef ref) {
    final id = piece.entry.catalogId;
    if (id == null || !ref.watch(canUseOnlineServicesProvider)) return null;
    final l10n = AppLocalizations.of(context);
    void open() => unawaited(
      showLeaderboard(
        context,
        scoreId: id,
        title: piece.entry.displayTitle(l10n),
        opening: OpeningStaff(
          openingNotes: piece.entry.openingNotes,
          drums: piece.instrument == AppInstrument.drums,
          timeSignature: piece.entry.timeSig,
        ),
      ),
    );
    if (context.metrics.compact) {
      return RoundButton(
        icon: Icons.emoji_events_outlined,
        label: l10n.leaderboardOpenFull,
        onPressed: open,
      );
    }
    return ButtonScale(
      size: ButtonSize.small,
      child: ElevatedButton.icon(
        onPressed: open,
        icon: const Icon(Icons.emoji_events_outlined),
        label: Text(l10n.leaderboardOpenFull),
      ),
    );
  }
}
