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
import 'package:intl/intl.dart';

import '../components/badge_tile.dart';
import '../components/faded_bottom.dart';
import '../components/page_frame.dart';
import '../components/step_ladder.dart';
import '../l10n/gen/app_localizations.dart';
import '../layout/drawn_format.dart';
import '../services/achievements_service.dart';
import '../state/achievements_notifier.dart';
import '../state/badge_progress.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import '../theme/redesign_theme.dart';
import '../widgets/badge_texts.dart';
import '../widgets/section_retry.dart';

/// Every badge the server knows, by family, with the levels of the chosen one
/// (changes: add-achievement-badges, restyle-music-app).
///
/// Drawings: `Refonte-badges-*`.
class BadgesScreen extends StatelessWidget {
  const BadgesScreen({super.key});

  @override
  Widget build(BuildContext context) => const RedesignTheme(child: _Page());
}

class _Page extends ConsumerWidget {
  const _Page();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final badges = ref.watch(achievementsProvider);
    final view = badges.valueOrNull;
    return PageFrame(
      title: l10n.badgesTitle,
      trailing: view == null || view.isEmpty
          ? null
          : Text(
              l10n.badgesCount(earnedBadgeCount(view), badgeTiles(view).length),
              style: context.type.muted(
                context.metrics.compact ? TextSize.s14 : TextSize.s18,
                weight: FontWeight.w600,
              ),
            ),
      child: badges.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Align(
          alignment: Alignment.topCenter,
          child: SectionRetry(
            text: l10n.achievementsLoadError,
            onRetry: () => ref.read(achievementsProvider.notifier).refresh(),
          ),
        ),
        data: (view) =>
            view.isEmpty ? const SizedBox.shrink() : _Badges(view: view),
      ),
    );
  }
}

class _Badges extends ConsumerStatefulWidget {
  const _Badges({required this.view});
  final AchievementsView view;

  @override
  ConsumerState<_Badges> createState() => _BadgesState();
}

class _BadgesState extends ConsumerState<_Badges> {
  /// The badge shown in the panel; the nearest to be earned until one is chosen.
  String? _chosen;

  @override
  void initState() {
    super.initState();
    // The page was opened: the "new" marks go for the next visit.
    final at = widget.view.newestEarnedAt;
    if (at == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(achievementsSeenProvider.notifier).markSeen(at);
    });
  }

  @override
  Widget build(BuildContext context) {
    final view = widget.view;
    final tiles = badgeTiles(view);
    final selected =
        tiles.where((tile) => tile.id == _chosen).firstOrNull ??
        nextBadges(view, count: 1).firstOrNull ??
        tiles.first;
    final compact = context.metrics.compact;
    final gap = compact ? 14.0 : 24.0;
    final bottom = compact ? 14.0 : 28.0;
    final grid = _Grid(
      view: view,
      selected: selected.id,
      onSelected: (id) => setState(() => _chosen = id),
    );
    final panel = _Panel(tile: selected, languageCode: view.languageCode);
    final panelWidth = switch (context.drawnFormat) {
      DrawnFormat.phone => 288.0,
      DrawnFormat.tablet => 372.0,
      DrawnFormat.desktop => 380.0,
    };
    return LayoutBuilder(
      builder: (context, constraints) {
        // A narrow window has no room for both side by side.
        if (constraints.maxWidth < panelWidth * 2) {
          return ListView(
            padding: EdgeInsets.only(bottom: bottom),
            children: [
              panel,
              SizedBox(height: gap),
              grid,
            ],
          );
        }
        final list = SingleChildScrollView(
          padding: EdgeInsets.only(bottom: bottom),
          child: grid,
        );
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: gap,
          children: [
            Expanded(child: compact ? FadedBottom(child: list) : list),
            Padding(
              padding: EdgeInsets.only(bottom: bottom),
              child: SizedBox(width: panelWidth, child: panel),
            ),
          ],
        );
      },
    );
  }
}

class _Grid extends StatelessWidget {
  const _Grid({
    required this.view,
    required this.selected,
    required this.onSelected,
  });

  static const _columns = 4;

  final AchievementsView view;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: switch (context.drawnFormat) {
      DrawnFormat.phone => 2,
      DrawnFormat.desktop => 14,
      DrawnFormat.tablet => 28,
    },
    children: [
      for (final row in packFamilies(view, columns: _columns))
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final run in row)
              Expanded(flex: run.tiles.length, child: _family(context, run)),
            if (_columns -
                    row.fold<int>(0, (sum, run) => sum + run.tiles.length)
                case final free when free > 0)
              Spacer(flex: free),
          ],
        ),
    ],
  );

  Widget _family(BuildContext context, BadgeRun run) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    return Column(
      key: run.isFirst ? Key('badge-family-${run.family.family}') : null,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (run.isFirst)
          Semantics(
            header: true,
            child: Text(
              badgeFamilyLabel(l10n, run.family.family),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.visible,
              style: context.type.title(
                compact ? TitleSize.s15 : TitleSize.s20,
                weight: FontWeight.w700,
              ),
            ),
          ),
        Row(
          children: [
            for (final tile in run.tiles)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: _tile(l10n, context, tile),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _tile(
    AppLocalizations l10n,
    BuildContext context,
    AchievementTileView tile,
  ) {
    final badge = tile.badge;
    return BadgeTile(
      key: Key('badge-tile-${tile.id}'),
      seal: TileSeal(
        tile,
        size: switch (context.drawnFormat) {
          DrawnFormat.phone => 54,
          DrawnFormat.desktop => 84,
          DrawnFormat.tablet => 94,
        },
      ),
      name: badge.labelIn(view.languageCode),
      status: tile.earned
          ? l10n.achievementEarned
          : l10n.badgeProgressOf('${badge.value}', badge.threshold),
      earned: tile.earned,
      selected: tile.id == selected,
      tag: tile.isNew ? l10n.achievementNew : null,
      onPressed: () => onSelected(tile.id),
    );
  }
}

/// The chosen badge: the level aimed at, what it asks, and all its levels.
class _Panel extends StatelessWidget {
  const _Panel({required this.tile, required this.languageCode});

  final AchievementTileView tile;
  final String languageCode;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final target = tile.target;
    final description = target.descriptionIn(languageCode);
    final seal = TileSeal(
      tile,
      towardsNext: true,
      size: switch (context.drawnFormat) {
        DrawnFormat.phone => 70,
        DrawnFormat.desktop => 148,
        DrawnFormat.tablet => 176,
      },
    );
    final heading = Column(
      crossAxisAlignment: compact
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        Text(
          target.labelIn(languageCode),
          textAlign: compact ? TextAlign.start : TextAlign.center,
          style: context.type.title(compact ? TitleSize.s21 : TitleSize.s36),
        ),
        Text(
          target.earned
              ? l10n.achievementEarned
              : l10n.badgeProgressOf(
                  compact
                      ? '${target.value}'
                      : badgeAmount(l10n, target, target.value),
                  target.threshold,
                ),
          style: context.type.title(
            compact ? TitleSize.s15 : TitleSize.s19,
            weight: FontWeight.w700,
            color: target.earned ? tokens.success : tokens.accent,
          ),
        ),
      ],
    );
    return Card(
      key: const Key('badge-panel'),
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 16 : 28,
          vertical: compact ? 14 : 28,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (compact)
              Row(
                spacing: 14,
                children: [
                  seal,
                  Expanded(child: heading),
                ],
              )
            else ...[
              Center(child: seal),
              const SizedBox(height: Gaps.md),
              heading,
            ],
            if (description.isNotEmpty) ...[
              SizedBox(height: compact ? 12 : 14),
              Text(
                description,
                textAlign: compact ? TextAlign.start : TextAlign.center,
                style: context.type.muted(
                  compact ? TextSize.s14 : TextSize.s18,
                ),
              ),
            ],
            SizedBox(height: compact ? 24 : 56),
            StepLadder(
              steps: [for (final level in tile.ladder) _step(l10n, level)],
            ),
          ],
        ),
      ),
    );
  }

  LadderStep _step(AppLocalizations l10n, AchievementBadgeView level) {
    final earnedAt = level.earnedAt;
    final aimed = level.key == tile.next?.key;
    return LadderStep(
      title: badgeAmount(l10n, level, level.threshold),
      state: level.earned
          ? LadderStepState.done
          : aimed
          ? LadderStepState.current
          : LadderStepState.later,
      detail: level.earned
          ? earnedAt == null
                ? l10n.achievementEarned
                : l10n.achievementEarnedOn(
                    DateFormat.MMMMd(l10n.localeName).format(earnedAt),
                  )
          : aimed
          ? badgeRemaining(l10n, level, long: false)
          : null,
    );
  }
}
