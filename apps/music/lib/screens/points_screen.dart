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

import '../components/big_number.dart';
import '../components/buttons.dart';
import '../components/fill_column.dart';
import '../components/page_frame.dart';
import '../l10n/gen/app_localizations.dart';
import '../layout/drawn_format.dart';
import '../services/curator_rewards_service.dart';
import '../state/curator_profile_notifier.dart';
import '../state/now_provider.dart';
import '../state/points_movement.dart';
import '../state/reward_shop_notifier.dart';
import '../state/streak_notifier.dart';
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import '../theme/redesign_theme.dart';
import '../widgets/level_progress.dart';
import '../widgets/section_retry.dart';
import 'soundfonts_screen.dart';

/// The points: how many are left, how they are earned, what they are for, and
/// the latest movements (changes: restyle-music-app, extend-music-list-details).
///
/// Drawings: `Refonte-points-*`, `Refonte-points-morceaux-*`,
/// `Refonte-points-vide-*`.
class PointsScreen extends StatelessWidget {
  const PointsScreen({super.key});

  @override
  Widget build(BuildContext context) => const RedesignTheme(child: _Page());
}

/// Opens the sounds, where the points are spent.
void openSounds(BuildContext context) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(builder: (_) => const SoundFontsScreen()));

class _Page extends ConsumerWidget {
  const _Page();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return PageFrame(
      title: l10n.pointsTitle,
      child: ref
          .watch(curatorProfileProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => Align(
              alignment: Alignment.topCenter,
              child: SectionRetry(
                text: l10n.pointsLoadError,
                onRetry: () =>
                    ref.read(curatorProfileProvider.notifier).refresh(),
              ),
            ),
            data: (rewards) => _Points(rewards: rewards),
          ),
    );
  }
}

class _Points extends StatelessWidget {
  const _Points({required this.rewards});
  final CuratorRewardsView rewards;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final gap = compact ? 12.0 : 20.0;
    final leftWidth = switch (context.drawnFormat) {
      DrawnFormat.phone => 276.0,
      DrawnFormat.tablet => 410.0,
      DrawnFormat.desktop => 420.0,
    };
    final left = [_Balance(rewards: rewards), if (!compact) const _Uses()];
    final right = [const _HowToEarn(), _Movements(movements: rewards.recent)];
    return Padding(
      padding: EdgeInsets.only(bottom: compact ? 14 : 28),
      child: LayoutBuilder(
        builder: (context, constraints) =>
            // A narrow window has no room for the two columns.
            constraints.maxWidth < leftWidth * 1.8
            ? FillColumn(gap: gap, children: [...left, ...right])
            : Row(
                spacing: gap,
                children: [
                  SizedBox(
                    width: leftWidth,
                    child: FillColumn(gap: gap, children: left),
                  ),
                  Expanded(
                    child: FillColumn(gap: gap, children: right),
                  ),
                ],
              ),
      ),
    );
  }
}

/// A card of the page, with its title when it has one.
class _Block extends StatelessWidget {
  const _Block({this.title, required this.children});

  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return Card(
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 16 : 28,
          vertical: compact ? 10 : 24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title case final title?)
              Padding(
                padding: EdgeInsets.only(bottom: compact ? 4 : 10),
                child: Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: context.type.title(
                      compact ? TitleSize.s17 : TitleSize.s22,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _Balance extends StatelessWidget {
  const _Balance({required this.rewards});
  final CuratorRewardsView rewards;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final tablet = context.drawnFormat == DrawnFormat.tablet;
    return _Block(
      children: [
        SizedBox(height: compact ? 10 : 12),
        MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BigNumber(
                rewards.spendableBalance,
                size: compact ? BigNumberSize.s72 : BigNumberSize.s128,
              ),
              SizedBox(height: compact ? 2 : 10),
              Text(
                l10n.pointsToSpend(rewards.spendableBalance),
                style: context.type.title(
                  compact ? TitleSize.s17 : TitleSize.s22,
                  weight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: compact ? 8 : 14),
        ButtonScale(
          size: ButtonSize.large,
          child: FilledButton.icon(
            key: const Key('points-choose-sound'),
            onPressed: () => openSounds(context),
            icon: const Icon(Icons.graphic_eq),
            label: Text(l10n.pointsChooseSound),
          ),
        ),
        SizedBox(height: compact ? 20 : (tablet ? 48 : 34)),
        LevelProgress(
          rewards: rewards,
          titleSize: compact ? TitleSize.s20 : TitleSize.s28,
        ),
        SizedBox(height: compact ? 12 : 16),
        Text(
          l10n.pointsLevelNote,
          style: context.type.muted(compact ? TextSize.s14 : TextSize.s16),
        ),
        if (!compact) SizedBox(height: tablet ? 40 : 16),
      ],
    );
  }
}

class _Uses extends ConsumerWidget {
  const _Uses();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    // The price is the server's; it only tells it while a streak can be saved.
    final cost = ref.watch(streakProvider).valueOrNull?.recoverCost ?? 0;
    return _Block(
      title: l10n.pointsUsesTitle,
      children: [
        _Line(
          leading: Icon(
            Icons.lock_open,
            size: 26,
            color: context.tokens.accent,
          ),
          title: l10n.pointsUseSound,
          text: l10n.pointsUseSoundWhere,
        ),
        _Line(
          leading: Icon(
            Icons.local_fire_department,
            size: 26,
            color: context.tokens.accent,
          ),
          title: l10n.pointsUseStreak,
          text: l10n.pointsUseStreakCost(cost > 0 ? cost : _usualStreakCost),
        ),
      ],
    );
  }
}

/// The price of a streak resumed when the server says nothing else.
const _usualStreakCost = 30;

class _HowToEarn extends StatelessWidget {
  const _HowToEarn();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    return _Block(
      title: l10n.pointsEarnTitle,
      children: [
        for (final (icon, title, text) in [
          (
            Icons.play_arrow,
            l10n.pointsEarnPlay,
            compact ? l10n.pointsEarnPlayShort : l10n.pointsEarnPlayText,
          ),
          (Icons.repeat, l10n.pointsEarnPassage, l10n.pointsEarnPassageText),
          (Icons.stars, l10n.pointsEarnReview, l10n.pointsEarnReviewText),
        ])
          _Line(
            leading: CircleAvatar(
              radius: compact ? 20 : 26,
              backgroundColor: context.tokens.accentSoft,
              child: Icon(
                icon,
                size: compact ? 22 : 26,
                color: context.tokens.accent,
              ),
            ),
            title: title,
            text: text,
          ),
        SizedBox(height: compact ? 10 : 12),
        Text(
          compact ? l10n.pointsLimitShort : l10n.pointsLimit,
          style: context.type.muted(compact ? TextSize.s13 : TextSize.s15),
        ),
      ],
    );
  }
}

/// A sign, a title and a text.
class _Line extends StatelessWidget {
  const _Line({required this.leading, required this.title, required this.text});

  final Widget leading;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return MergeSemantics(
      child: Padding(
        padding: EdgeInsets.symmetric(
          vertical: switch (context.drawnFormat) {
            DrawnFormat.phone => 7,
            DrawnFormat.desktop => 14,
            DrawnFormat.tablet => 20,
          },
        ),
        child: Row(
          spacing: compact ? 12 : 18,
          children: [
            leading,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: context.type.title(
                      compact ? TitleSize.s15 : TitleSize.s18,
                      weight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    text,
                    style: context.type.muted(
                      compact ? TextSize.s13 : TextSize.s15,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Movements extends StatelessWidget {
  const _Movements({required this.movements});
  final List<RewardActivityView> movements;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    return _Block(
      title: l10n.pointsMovesTitle,
      children: movements.isEmpty
          ? [
              Text(
                l10n.pointsMovesEmpty,
                key: const Key('points-empty'),
                style: context.type.muted(
                  compact ? TextSize.s14 : TextSize.s17,
                ),
              ),
            ]
          : [
              for (final (index, movement) in movements.indexed) ...[
                if (index > 0) const Divider(),
                _Movement(movement),
              ],
            ],
    );
  }
}

class _Movement extends ConsumerWidget {
  const _Movement(this.movement);
  final RewardActivityView movement;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final sounds = movement.kind == 'redeem'
        ? ref.watch(rewardShopItemsByKeyProvider)
        : const <String, RewardShopItemView>{};
    final earned = movement.amount >= 0;
    final title = Text(
      pointsMovementLabel(
        l10n,
        movement,
        soundName: (key) => sounds[key]?.label,
      ),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: context.type.title(
        compact ? TitleSize.s15 : TitleSize.s18,
        weight: FontWeight.w600,
      ),
    );
    final date = Text(
      relativeDay(l10n, movement.createdAt, ref.watch(nowFnProvider)()),
      style: context.type.muted(compact ? TextSize.s14 : TextSize.s15),
    );
    return MergeSemantics(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: switch (context.drawnFormat) {
            DrawnFormat.phone => 48,
            DrawnFormat.desktop => 72,
            DrawnFormat.tablet => 84,
          },
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            spacing: Gaps.lg,
            children: [
              Expanded(
                child: compact
                    ? title
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [title, date],
                      ),
              ),
              if (compact) date,
              ConstrainedBox(
                constraints: BoxConstraints(minWidth: compact ? 38 : 48),
                child: Text(
                  earned ? '+${movement.amount}' : '−${-movement.amount}',
                  textAlign: TextAlign.end,
                  style: context.type.title(
                    compact ? TitleSize.s16 : TitleSize.s22,
                    weight: FontWeight.w700,
                    color: earned ? tokens.success : tokens.mutedText,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
