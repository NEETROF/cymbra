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

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../components/buttons.dart';
import '../components/cards.dart';
import '../components/discord_band.dart';
import '../components/drum_kit_picture.dart';
import '../components/header_pill.dart';
import '../components/play_buttons.dart';
import '../components/progress_marks.dart';
import '../components/score_bar.dart';
import '../l10n/gen/app_localizations.dart';
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';

/// A played piece as the home shows it.
class HomePiece {
  const HomePiece({
    required this.title,
    required this.score,
    required this.onPlay,
    this.composer = '',
    this.notes,
  });

  final String title;
  final String composer;

  /// Best score on the whole piece, 0 to 100.
  final int score;
  final VoidCallback onPlay;

  /// The opening notes, drawn on the paper. The paper stays blank without them.
  final Widget? notes;
}

/// The card beside the pieces to replay.
sealed class HomeSide {
  const HomeSide();
}

class HomeLesson extends HomeSide {
  const HomeLesson({
    required this.title,
    required this.done,
    required this.total,
    required this.onContinue,
  });

  final String title;

  /// Lessons done, out of those of the block.
  final int done;
  final int total;
  final VoidCallback onContinue;
}

class HomeKit extends HomeSide {
  const HomeKit({required this.onSetUp});

  final VoidCallback onSetUp;
}

/// The home of a player who has played six pieces or more, without the places
/// (change: restyle-music-app). It only shows what it receives.
///
/// Drawings: `Refonte-accueil-provisoire-*`,
/// `Refonte-batterie-accueil-provisoire-*`.
class HomeView extends StatelessWidget {
  const HomeView({
    super.key,
    required this.latest,
    required this.others,
    required this.replay,
    required this.side,
    required this.playedDays,
    required this.streak,
    required this.onStreak,
    required this.onProfile,
    this.onAll,
    this.onDiscord,
  });

  final HomePiece latest;

  /// The two pieces after the latest.
  final List<HomePiece> others;

  /// The three pieces after those.
  final List<HomePiece> replay;
  final HomeSide side;

  /// Days played this week, from 1 for Monday to 7.
  final Set<int> playedDays;
  final int streak;

  /// The streak and the profile are in the header of a phone only: elsewhere
  /// the week card and the rail hold them.
  final VoidCallback onStreak;
  final VoidCallback onProfile;

  /// Hidden while there is no list to open.
  final VoidCallback? onAll;

  /// Hidden while the community cannot be opened.
  final VoidCallback? onDiscord;

  @override
  Widget build(BuildContext context) =>
      context.metrics.compact ? _PhoneHome(home: this) : _LargeHome(home: this);
}

/// How much taller than usual the player's text size is, 0 when it is not.
double _extraText(BuildContext context) =>
    math.max(0, MediaQuery.textScalerOf(context).scale(10) / 10 - 1);

/// Fills the height it is given, and scrolls when it is lower than [minHeight].
class _FillOrScroll extends StatelessWidget {
  const _FillOrScroll({
    required this.minHeight,
    required this.padding,
    required this.child,
  });

  final double minHeight;
  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      child: SizedBox(
        height: math.max(box.maxHeight, minHeight),
        child: Padding(padding: padding, child: child),
      ),
    ),
  );
}

class _LargeHome extends StatelessWidget {
  const _LargeHome({required this.home});

  final HomeView home;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final inset = MediaQuery.paddingOf(context);
    final tall = MediaQuery.sizeOf(context).height >= 1000;
    final side = tall ? 368.0 : 380.0;
    final extra = _extraText(context);
    final gap = tall ? Gaps.xxl + 4 : 22.0;
    return _FillOrScroll(
      minHeight: 780 + inset.top + 200 * extra,
      padding: EdgeInsets.fromLTRB(
        tall ? 28 : 32,
        inset.top + (tall ? 17.5 : 25.5),
        tall ? 24 : 32,
        tall ? 42 : 28,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 58.5,
            child: Align(
              alignment: Alignment.topLeft,
              child: _Heading(l10n.homeLatest, TitleSize.s32),
            ),
          ),
          Expanded(
            child: _TwoColumns(
              side: side,
              gap: Gaps.xl,
              main: _LatestCard(piece: home.latest),
              aside: _Pair(
                gap: Gaps.xl,
                children: [
                  for (final piece in home.others) _OtherCard(piece: piece),
                ],
              ),
            ),
          ),
          SizedBox(height: gap),
          SizedBox(
            height: (tall ? 288 : 268) + 60 * extra,
            child: _TwoColumns(
              side: side,
              gap: Gaps.xl,
              main: _Replay(
                pieces: home.replay,
                onAll: home.onAll,
                paper: tall ? 148 : 116,
              ),
              aside: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: (tall ? 152 : 132) + 60 * extra,
                    child: _SideCard(side: home.side),
                  ),
                  const SizedBox(height: Gaps.lg),
                  Expanded(child: _WeekCard(playedDays: home.playedDays)),
                ],
              ),
            ),
          ),
          if (home.onDiscord case final onDiscord?) ...[
            SizedBox(height: tall ? 22 : Gaps.md),
            DiscordBand(height: tall ? 56 : 50, onJoin: onDiscord),
          ],
        ],
      ),
    );
  }
}

class _PhoneHome extends StatelessWidget {
  const _PhoneHome({required this.home});

  final HomeView home;

  @override
  Widget build(BuildContext context) => _FillOrScroll(
    minHeight: 426 + 200 * _extraText(context),
    padding: EdgeInsets.fromLTRB(
      Gaps.lg,
      Gaps.xs,
      math.max(MediaQuery.paddingOf(context).right + Gaps.sm, Gaps.lg),
      14,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: 42, child: _PhoneHeader(home: home)),
        Expanded(
          child: _TwoColumns(
            side: 278,
            gap: Gaps.md,
            main: _LatestCard(piece: home.latest),
            aside: _Pair(
              gap: Gaps.md,
              children: [
                for (final piece in home.others) _OtherCard(piece: piece),
              ],
            ),
          ),
        ),
        SizedBox(
          height: 144 + 60 * _extraText(context),
          child: _TwoColumns(
            side: 278,
            gap: Gaps.md,
            main: _Replay(pieces: home.replay, onAll: home.onAll, paper: 44),
            aside: Padding(
              padding: const EdgeInsets.only(top: Gaps.md),
              child: _SideCard(side: home.side),
            ),
          ),
        ),
      ],
    ),
  );
}

class _TwoColumns extends StatelessWidget {
  const _TwoColumns({
    required this.main,
    required this.aside,
    required this.side,
    required this.gap,
  });

  final Widget main;
  final Widget aside;
  final double side;
  final double gap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: main),
        SizedBox(width: gap),
        // A narrower screen than the drawn ones narrows both columns.
        SizedBox(width: math.min(side, box.maxWidth * .4), child: aside),
      ],
    ),
  );
}

class _Pair extends StatelessWidget {
  const _Pair({required this.children, required this.gap});

  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: gap,
    children: [for (final child in children) Expanded(child: child)],
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text, this.size, {this.weight = FontWeight.w800});

  final String text;
  final TitleSize size;
  final FontWeight weight;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: context.type.title(size, weight: weight),
    ),
  );
}

class _PhoneHeader extends StatelessWidget {
  const _PhoneHeader({required this.home});

  final HomeView home;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = context.tokens;
    return Row(
      spacing: Gaps.sm,
      children: [
        Expanded(child: _Heading(l10n.homeLatest, TitleSize.s20)),
        if (home.onDiscord case final onDiscord?)
          HeaderPill(
            label: l10n.discordJoinSpoken,
            color: DiscordColors.background,
            onTap: onDiscord,
            children: [
              const Icon(
                Icons.discord,
                size: 19,
                color: DiscordColors.foreground,
              ),
              Text(
                'Discord',
                style: context.type.text(
                  TextSize.s14,
                  weight: FontWeight.w700,
                  color: DiscordColors.foreground,
                ),
              ),
            ],
          ),
        HeaderPill(
          label: l10n.streakChipTooltip(home.streak),
          color: tokens.accentSoft,
          onTap: home.onStreak,
          children: [
            Icon(Icons.local_fire_department, size: 19, color: tokens.accent),
            Text(
              '${home.streak}',
              style: context.type.text(
                TextSize.s15,
                weight: FontWeight.w700,
                color: tokens.accent,
              ),
            ),
          ],
        ),
        HeaderPill(
          label: l10n.accountProfile,
          color: tokens.raised,
          onTap: home.onProfile,
          children: [Icon(Icons.person, size: 20, color: tokens.text)],
        ),
      ],
    );
  }
}

class _LatestCard extends StatelessWidget {
  const _LatestCard({required this.piece});

  final HomePiece piece;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return PaperSurface(
      radius: context.metrics.card,
      padding: compact
          ? const EdgeInsets.fromLTRB(16, 8, 14, 14)
          : const EdgeInsets.fromLTRB(28, 13.5, 24, 32),
      child: Builder(
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              spacing: compact ? 14 : 24,
              children: [
                Flexible(
                  child: _Heading(
                    piece.title,
                    compact ? TitleSize.s20 : TitleSize.s32,
                  ),
                ),
                Flexible(
                  child: Text(
                    piece.composer,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.muted(
                      compact ? TextSize.s13 : TextSize.s16,
                      weight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            Expanded(child: piece.notes ?? const SizedBox.shrink()),
            Row(
              children: [
                SizedBox(
                  width: compact ? 56 : 88,
                  child: _Score(
                    piece.score,
                    compact ? TitleSize.s22 : TitleSize.s32,
                    weight: FontWeight.w800,
                  ),
                ),
                Expanded(child: _Bar(piece, height: compact ? 10 : 14)),
                SizedBox(width: compact ? 6 : Gaps.lg),
                ButtonScale(
                  size: ButtonSize.medium,
                  child: FilledButton.icon(
                    onPressed: piece.onPlay,
                    icon: const Icon(Icons.play_arrow),
                    label: Text(AppLocalizations.of(context).homeResume),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Score extends StatelessWidget {
  const _Score(this.score, this.size, {required this.weight});

  final int score;
  final TitleSize size;
  final FontWeight weight;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        AppLocalizations.of(context).homeScore(score),
        maxLines: 1,
        style: context.type.title(size, weight: weight),
      ),
    ),
  );
}

class _Bar extends StatelessWidget {
  const _Bar(this.piece, {this.height});

  final HomePiece piece;
  final double? height;

  @override
  Widget build(BuildContext context) => ScoreBar(
    value: piece.score / 100,
    height: height,
    // Without the places, no score is called mastered.
    masteredAt: double.infinity,
    semanticLabel: AppLocalizations.of(context).homeScoreSpoken(piece.score),
  );
}

class _OtherCard extends StatelessWidget {
  const _OtherCard({required this.piece});

  final HomePiece piece;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final paper = PaperSurface(
      radius: compact ? 10 : 16,
      child: SizedBox.expand(child: piece.notes),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Gaps.sm),
        child: compact
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AspectRatio(aspectRatio: 104 / 96, child: paper),
                  Expanded(child: _phoneSide(context)),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: paper),
                  _largeFoot(context),
                ],
              ),
      ),
    );
  }

  Widget _largeFoot(BuildContext context) => SizedBox(
    height: 96 + 40 * _extraText(context),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 8, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Heading(piece.title, TitleSize.s20, weight: FontWeight.w700),
          const SizedBox(height: Gaps.xs),
          Row(
            children: [
              SizedBox(
                width: 52,
                child: _Score(
                  piece.score,
                  TitleSize.s18,
                  weight: FontWeight.w700,
                ),
              ),
              Expanded(child: _Bar(piece)),
              const SizedBox(width: Gaps.lg),
              RoundPlayButton(
                label: AppLocalizations.of(
                  context,
                ).homeResumePiece(piece.title),
                onPressed: piece.onPlay,
              ),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _phoneSide(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: Gaps.sm, right: Gaps.xs),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: Gaps.xs, top: 5),
          child: _Heading(piece.title, TitleSize.s15, weight: FontWeight.w700),
        ),
        Padding(
          padding: const EdgeInsets.only(left: Gaps.xs),
          child: Row(
            children: [
              SizedBox(
                width: 38,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: ExcludeSemantics(
                    child: Text(
                      AppLocalizations.of(context).homeScore(piece.score),
                      style: context.type.muted(
                        TextSize.s13,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(child: _Bar(piece)),
            ],
          ),
        ),
        const Spacer(),
        ButtonScale(
          size: ButtonSize.small,
          child: ElevatedButton.icon(
            onPressed: piece.onPlay,
            icon: const Icon(Icons.play_arrow),
            label: Text(AppLocalizations.of(context).navPlay),
          ),
        ),
      ],
    ),
  );
}

class _Replay extends StatelessWidget {
  const _Replay({
    required this.pieces,
    required this.onAll,
    required this.paper,
  });

  final List<HomePiece> pieces;
  final VoidCallback? onAll;

  /// Height of the paper of each piece.
  final double paper;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: compact ? 40 : 44,
          child: Row(
            children: [
              Expanded(
                child: _Heading(
                  l10n.homeReplay,
                  compact ? TitleSize.s16 : TitleSize.s24,
                  weight: FontWeight.w700,
                ),
              ),
              if (onAll != null)
                TrailingIconButton(
                  label: l10n.homeAll,
                  icon: Icons.chevron_right,
                  onPressed: onAll!,
                ),
            ],
          ),
        ),
        if (!compact) const SizedBox(height: 6),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: compact ? 10 : 16,
            children: [
              for (final piece in pieces)
                Expanded(
                  child: _ReplayPiece(piece: piece, paper: paper),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ReplayPiece extends StatelessWidget {
  const _ReplayPiece({required this.piece, required this.paper});

  final HomePiece piece;
  final double paper;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final l10n = AppLocalizations.of(context);
    final label = l10n.homeReplayPiece(piece.title);
    // The button overflows the paper by 22 on the larger screens.
    return SizedBox(
      height: paper + (compact ? 42 : 52) + 40 * _extraText(context),
      child: Stack(
        children: [
          Positioned.fill(
            bottom: null,
            child: SizedBox(
              height: paper,
              child: PaperSurface(
                radius: compact ? 10 : 16,
                child: compact
                    ? Row(
                        children: [
                          Expanded(child: SizedBox.expand(child: piece.notes)),
                          SmallPlayButton(
                            label: label,
                            onPressed: piece.onPlay,
                          ),
                        ],
                      )
                    : SizedBox.expand(child: piece.notes),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: compact ? 0 : 62,
            top: paper + (compact ? 4 : 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Heading(
                  piece.title,
                  compact ? TitleSize.s13 : TitleSize.s17,
                  weight: FontWeight.w700,
                ),
                Semantics(
                  label: l10n.homeScoreSpoken(piece.score),
                  excludeSemantics: true,
                  child: Text(
                    l10n.homeScore(piece.score),
                    style: context.type.muted(
                      compact ? TextSize.s12 : TextSize.s14,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (!compact)
            Positioned(
              right: 6,
              top: paper - 26,
              child: RoundPlayButton(
                label: label,
                onPressed: piece.onPlay,
                ring: context.tokens.background,
              ),
            ),
        ],
      ),
    );
  }
}

class _SideCard extends StatelessWidget {
  const _SideCard({required this.side});

  final HomeSide side;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final l10n = AppLocalizations.of(context);
    final side = this.side;
    final (label, title, action, onAction) = switch (side) {
      HomeLesson() => (
        l10n.homeNextLesson,
        side.title,
        l10n.continueLabel,
        side.onContinue,
      ),
      HomeKit() => (
        compact ? l10n.homeKitConnectedShort : l10n.homeKitConnected,
        l10n.homeKit,
        compact ? l10n.homeKitSetUpShort : l10n.homeKitSetUp,
        side.onSetUp,
      ),
    };
    final button = ButtonScale(
      size: ButtonSize.small,
      child: ElevatedButton(onPressed: onAction, child: Text(action)),
    );
    return Card(
      child: Stack(
        children: [
          if (side is HomeKit)
            Positioned(
              right: compact ? 0 : 8,
              bottom: 0,
              child: DrumKitPicture(width: compact ? 146 : 200),
            ),
          Positioned.fill(
            child: Padding(
              padding: compact
                  ? const EdgeInsets.fromLTRB(16, 15, 16, 10)
                  : const EdgeInsets.fromLTRB(22, 18, 22, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    spacing: 7,
                    children: [
                      if (side is HomeKit)
                        StatusDot(color: context.tokens.success),
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.type.muted(
                            compact ? TextSize.s12 : TextSize.s14,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: compact ? 1 : 4),
                  _Heading(
                    title,
                    compact ? TitleSize.s17 : TitleSize.s22,
                    weight: FontWeight.w700,
                  ),
                  const Spacer(),
                  switch (side) {
                    HomeLesson() when compact => button,
                    HomeLesson() => Row(
                      children: [
                        button,
                        const SizedBox(width: Gaps.md),
                        Expanded(
                          child: StepDots(done: side.done, total: side.total),
                        ),
                      ],
                    ),
                    HomeKit() => Align(
                      alignment: Alignment.centerLeft,
                      child: button,
                    ),
                  },
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WeekCard extends StatelessWidget {
  const _WeekCard({required this.playedDays});

  final Set<int> playedDays;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final names = DateFormat('', l10n.localeName).dateSymbols;
    String initial(int day) => names.STANDALONENARROWWEEKDAYS[day % 7];
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.homeWeek,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.muted(
                      TextSize.s14,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  l10n.homeWeekDays(playedDays.length),
                  style: context.type.text(
                    TextSize.s14,
                    weight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            // The sentence above already says it.
            Expanded(
              child: ExcludeSemantics(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 6,
                  children: [
                    for (var day = 1; day <= 7; day++)
                      Expanded(
                        child: DayCell(
                          label: initial(day),
                          played: playedDays.contains(day),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
