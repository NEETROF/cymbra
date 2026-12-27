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
import '../components/chips.dart';
import '../components/discord_band.dart';
import '../components/drum_kit_picture.dart';
import '../components/header_pill.dart';
import '../components/middle_c_picture.dart';
import '../components/play_buttons.dart';
import '../components/progress_marks.dart';
import '../components/score_bar.dart';
import '../components/state_panels.dart';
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

  /// Null for a piece that is not on the device while offline: it is shown
  /// without a play button.
  final VoidCallback? onPlay;

  /// The opening notes, drawn on the paper. The paper stays blank without them.
  final Widget? notes;
}

/// An included piece suggested to a new player.
class HomeSuggestion {
  const HomeSuggestion({
    required this.title,
    required this.level,
    required this.onPlay,
    this.notes,
  });

  final String title;
  final String level;
  final VoidCallback onPlay;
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
  const HomeKit({required this.onSetUp, this.pieces = 0});

  /// Pads and cymbals of the kit, said on the first day.
  final int pieces;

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
    this.offline = false,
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

  /// Says so in the header, in place of the community.
  final bool offline;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final pair = _Pair(
      gap: compact ? Gaps.md : Gaps.xl,
      children: [for (final piece in others) _OtherCard(piece: piece)],
    );
    return _HomeFrame(
      title: l10n.homeLatest,
      offline: offline
          ? (compact ? l10n.homeOfflineKeptShort : l10n.homeOfflineKept)
          : null,
      onDiscord: onDiscord,
      phoneActions: _accountPills(
        context,
        streak: streak,
        onStreak: onStreak,
        onProfile: onProfile,
      ),
      top: (side) => _TwoColumns(
        side: side,
        main: _LatestCard(piece: latest),
        aside: pair,
      ),
      bottom: (side, paper, sideHeight) => _TwoColumns(
        side: side,
        main: _PieceRow(
          title: l10n.homeReplay,
          onAll: onAll,
          tiles: [
            for (final piece in replay)
              _PieceTile(
                title: piece.title,
                label: l10n.homeReplayPiece(piece.title),
                onPlay: piece.onPlay,
                notes: piece.notes,
                paper: paper,
                foot: _ReplayScore(piece: piece),
              ),
          ],
        ),
        aside: compact
            ? Padding(
                padding: const EdgeInsets.only(top: Gaps.md),
                child: _SideCard(side: this.side),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: sideHeight,
                    child: _SideCard(side: this.side),
                  ),
                  const SizedBox(height: Gaps.lg),
                  Expanded(child: _WeekCard(playedDays: playedDays)),
                ],
              ),
      ),
    );
  }
}

/// The home of a player who has played nothing yet on this instrument (change:
/// restyle-music-app): three included pieces, and the first lesson or the kit.
///
/// Drawings: `Refonte-accueil-provisoire-vide-*`,
/// `Refonte-batterie-accueil-provisoire-vide-*`.
class FirstDayView extends StatelessWidget {
  const FirstDayView({
    super.key,
    required this.suggestions,
    required this.side,
    required this.playedDays,
    required this.streak,
    required this.onChoose,
    required this.onStreak,
    required this.onProfile,
    this.onSignIn,
    this.onSettings,
    this.onDiscord,
    this.offline = false,
  });

  final List<HomeSuggestion> suggestions;
  final HomeSide side;
  final Set<int> playedDays;
  final int streak;

  /// Opens the catalogue.
  final VoidCallback onChoose;
  final VoidCallback onStreak;
  final VoidCallback onProfile;

  /// Set for a guest, whose phone header has no streak and no profile.
  final VoidCallback? onSignIn;

  /// Hidden while the settings page does not exist.
  final VoidCallback? onSettings;
  final VoidCallback? onDiscord;
  final bool offline;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    return _HomeFrame(
      title: l10n.homeWelcome,
      offline: offline
          ? (compact ? l10n.homeOfflinePlayShort : l10n.homeOfflinePlay)
          : null,
      onDiscord: onDiscord,
      phoneActions: [
        if (onSignIn case final onSignIn?) ...[
          _iconPill(context, Icons.login, l10n.signIn, onSignIn),
          if (onSettings case final onSettings?)
            _iconPill(context, Icons.settings, l10n.homeSettings, onSettings),
        ] else
          ..._accountPills(
            context,
            streak: streak,
            onStreak: onStreak,
            onProfile: onProfile,
          ),
      ],
      top: (side) => _TwoColumns(
        side: side,
        main: EmptyState(
          title: l10n.homeFirstPiece,
          text: compact ? l10n.homeFirstPieceShort : l10n.homeFirstPieceText,
          titleSize: compact ? TitleSize.s20 : TitleSize.s36,
          actions: [
            FilledButton.icon(
              onPressed: onChoose,
              icon: const Icon(Icons.search),
              label: Text(l10n.homeChoose),
            ),
          ],
        ),
        aside: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Gaps.xl,
          children: [
            Expanded(child: _FirstSideCard(side: this.side)),
            if (!compact)
              SizedBox(
                height: 120 + 20 * _extraText(context),
                child: _WeekCard(playedDays: playedDays),
              ),
          ],
        ),
      ),
      bottom: (_, paper, _) => _PieceRow(
        title: l10n.homeStart,
        wide: true,
        tiles: [
          for (final piece in suggestions)
            _PieceTile(
              title: piece.title,
              label: l10n.homePlayPiece(piece.title),
              onPlay: piece.onPlay,
              notes: piece.notes,
              paper: paper + (compact ? 2 : 0),
              wide: true,
              foot: Text(
                piece.level,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.muted(
                  compact ? TextSize.s12 : TextSize.s14,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

List<Widget> _accountPills(
  BuildContext context, {
  required int streak,
  required VoidCallback onStreak,
  required VoidCallback onProfile,
}) {
  final l10n = AppLocalizations.of(context);
  final tokens = context.tokens;
  // A streak that has not started is quiet, as drawn.
  final color = streak > 0 ? tokens.accent : tokens.mutedText;
  return [
    HeaderPill(
      label: l10n.streakChipTooltip(streak),
      color: streak > 0 ? tokens.accentSoft : tokens.raised,
      onTap: onStreak,
      children: [
        Icon(Icons.local_fire_department, size: 19, color: color),
        Text(
          '$streak',
          style: context.type.text(
            TextSize.s15,
            weight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    ),
    _iconPill(context, Icons.person, l10n.accountProfile, onProfile),
  ];
}

Widget _iconPill(
  BuildContext context,
  IconData icon,
  String label,
  VoidCallback onTap,
) => HeaderPill(
  label: label,
  color: context.tokens.raised,
  onTap: onTap,
  children: [Icon(icon, size: 20, color: context.tokens.text)],
);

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

/// The layout every state of the home shares: header, a flexible top, a bottom
/// of a fixed height, and the community on the larger screens.
class _HomeFrame extends StatelessWidget {
  const _HomeFrame({
    required this.title,
    required this.offline,
    required this.onDiscord,
    required this.phoneActions,
    required this.top,
    required this.bottom,
  });

  final String title;

  /// What to say while offline, null when online.
  final String? offline;
  final VoidCallback? onDiscord;
  final List<Widget> phoneActions;

  /// Receives the width of the column on the side.
  final Widget Function(double side) top;

  /// Receives the width of the column on the side, the height of the paper of a
  /// piece, and that of the card on the side.
  final Widget Function(double side, double paper, double sideHeight) bottom;

  @override
  Widget build(BuildContext context) =>
      context.metrics.compact ? _phone(context) : _large(context);

  Widget _large(BuildContext context) {
    final inset = MediaQuery.paddingOf(context);
    final tall = MediaQuery.sizeOf(context).height >= 1000;
    final side = tall ? 368.0 : 380.0;
    final extra = _extraText(context);
    // Discord cannot open offline.
    final onDiscord = offline == null ? this.onDiscord : null;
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
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Gaps.lg,
              children: [
                if (offline == null)
                  Expanded(child: _Heading(title, TitleSize.s32))
                else ...[
                  _Heading(title, TitleSize.s32),
                  Expanded(
                    child: Align(
                      alignment: Alignment.topRight,
                      child: StatusChip(label: offline!, icon: Icons.wifi_off),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Expanded(child: top(side)),
          SizedBox(height: tall ? 32 : 22),
          SizedBox(
            height: (tall ? 288 : 268) + 60 * extra,
            child: bottom(
              side,
              tall ? 148 : 116,
              (tall ? 152 : 132) + 60 * extra,
            ),
          ),
          SizedBox(height: tall ? 22 : Gaps.md),
          // Its place stays when it is absent, as drawn.
          SizedBox(
            height: tall ? 56 : 50,
            child: onDiscord == null
                ? null
                : DiscordBand(height: tall ? 56 : 50, onJoin: onDiscord),
          ),
        ],
      ),
    );
  }

  Widget _phone(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _FillOrScroll(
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
          SizedBox(
            height: 42,
            child: Row(
              spacing: 11,
              children: [
                if (offline case final text?) ...[
                  _Heading(title, TitleSize.s20),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: StatusChip(label: text, icon: Icons.wifi_off),
                    ),
                  ),
                ] else
                  Expanded(child: _Heading(title, TitleSize.s20)),
                if (offline == null)
                  if (onDiscord case final onDiscord?)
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
                ...phoneActions,
              ],
            ),
          ),
          Expanded(child: top(278)),
          SizedBox(
            height: 144 + 60 * _extraText(context),
            child: bottom(278, 44, 132),
          ),
        ],
      ),
    );
  }
}

class _TwoColumns extends StatelessWidget {
  const _TwoColumns({
    required this.main,
    required this.aside,
    required this.side,
  });

  final Widget main;
  final Widget aside;
  final double side;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: main),
        SizedBox(width: context.metrics.compact ? Gaps.md : Gaps.xl),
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
                if (piece.onPlay == null)
                  const Flexible(child: _NeedsNetwork())
                else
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
              if (piece.onPlay case final onPlay?)
                RoundPlayButton(
                  label: AppLocalizations.of(
                    context,
                  ).homeResumePiece(piece.title),
                  onPressed: onPlay,
                )
              else
                const Flexible(child: _NeedsNetwork()),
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
        if (piece.onPlay == null)
          const Padding(
            padding: EdgeInsets.only(left: Gaps.xs, bottom: Gaps.md),
            child: _NeedsNetwork(),
          )
        else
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

class _PieceRow extends StatelessWidget {
  const _PieceRow({
    required this.title,
    required this.tiles,
    this.onAll,
    this.wide = false,
  });

  final String title;
  final List<Widget> tiles;
  final VoidCallback? onAll;

  /// Over the whole width, without a column on the side.
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: compact ? 40 : 44,
          child: Row(
            children: [
              Expanded(
                child: _Heading(
                  title,
                  compact ? TitleSize.s16 : TitleSize.s24,
                  weight: FontWeight.w700,
                ),
              ),
              if (onAll case final onAll?)
                TrailingIconButton(
                  label: AppLocalizations.of(context).homeAll,
                  icon: Icons.chevron_right,
                  onPressed: onAll,
                ),
            ],
          ),
        ),
        if (!compact) const SizedBox(height: 6),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: compact ? 10 : (wide ? 18 : 16),
            children: [for (final tile in tiles) Expanded(child: tile)],
          ),
        ),
      ],
    );
  }
}

/// A piece on its paper, with its name and a line below.
class _PieceTile extends StatelessWidget {
  const _PieceTile({
    required this.title,
    required this.label,
    required this.onPlay,
    required this.notes,
    required this.paper,
    required this.foot,
    this.wide = false,
  });

  final String title;

  /// Names the play button.
  final String label;
  final VoidCallback? onPlay;
  final Widget? notes;

  /// Height of the paper.
  final double paper;
  final Widget foot;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final onPlay = this.onPlay;
    final indent = wide ? 2.0 : 0.0;
    final titleSize = switch ((compact, wide)) {
      (true, false) => TitleSize.s13,
      (true, true) => TitleSize.s14,
      (false, false) => TitleSize.s17,
      (false, true) => TitleSize.s18,
    };
    // The button overflows the paper by 22 on the larger screens.
    return SizedBox(
      height: paper + (compact ? 42 : 58) + 40 * _extraText(context),
      child: Stack(
        children: [
          Positioned.fill(
            bottom: null,
            child: SizedBox(
              height: paper,
              child: PaperSurface(
                radius: compact ? 10 : (wide ? 18 : 16),
                child: Row(
                  children: [
                    Expanded(child: SizedBox.expand(child: notes)),
                    if (compact && onPlay != null)
                      SmallPlayButton(
                        label: label,
                        onPressed: onPlay,
                        size: wide ? 32 : 30,
                      ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: indent,
            right: compact || onPlay == null ? 0 : 62,
            top: paper + (compact ? 3 : (wide ? 11 : 8)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Heading(title, titleSize, weight: FontWeight.w700),
                foot,
              ],
            ),
          ),
          if (!compact && onPlay != null)
            Positioned(
              right: wide ? 8 : 6,
              top: paper - (wide ? 28 : 26),
              child: RoundPlayButton(
                label: label,
                onPressed: onPlay,
                ring: context.tokens.background,
              ),
            ),
        ],
      ),
    );
  }
}

/// The best score of a piece to replay, and whether it needs the network.
class _ReplayScore extends StatelessWidget {
  const _ReplayScore({required this.piece});

  final HomePiece piece;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final absent = piece.onPlay == null;
    return Semantics(
      label: absent
          ? '${l10n.homeScoreSpoken(piece.score)}, ${l10n.homeNeedsNetwork}'
          : l10n.homeScoreSpoken(piece.score),
      excludeSemantics: true,
      child: Row(
        spacing: 5,
        children: [
          if (absent)
            Icon(
              Icons.wifi_off,
              size: compact ? 15 : 18,
              color: context.tokens.leftHand,
            ),
          Flexible(
            child: Text(
              absent
                  ? '${l10n.homeScore(piece.score)} · ${l10n.homeNeedsNetwork}'
                  : l10n.homeScore(piece.score),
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
    );
  }
}

/// In place of a play button, for a piece that is not on the device.
class _NeedsNetwork extends StatelessWidget {
  const _NeedsNetwork();

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 5,
    children: [
      Icon(Icons.wifi_off, size: 18, color: context.tokens.leftHand),
      Flexible(
        child: Text(
          AppLocalizations.of(context).homeNeedsNetwork,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.type.muted(TextSize.s14, weight: FontWeight.w600),
        ),
      ),
    ],
  );
}

/// The taller card of the first day: the first lesson, or the kit.
class _FirstSideCard extends StatelessWidget {
  const _FirstSideCard({required this.side});

  final HomeSide side;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final l10n = AppLocalizations.of(context);
    final side = this.side;
    Widget label(String text) => Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: context.type.muted(
        compact ? TextSize.s12 : TextSize.s14,
        weight: FontWeight.w600,
      ),
    );
    Widget button(String text, VoidCallback onPressed) => ButtonScale(
      size: ButtonSize.small,
      child: ElevatedButton(onPressed: onPressed, child: Text(text)),
    );
    return Card(
      child: switch (side) {
        HomeLesson() => Padding(
          padding: compact
              ? const EdgeInsets.fromLTRB(16, 16, 16, 12)
              : const EdgeInsets.fromLTRB(22, 22, 22, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: PaperSurface(
                  radius: compact ? 10 : 16,
                  child: SizedBox.expand(
                    child: MiddleCPicture(semanticLabel: side.title),
                  ),
                ),
              ),
              SizedBox(height: compact ? 9 : 12),
              label(l10n.homeFirstLesson),
              _Heading(
                side.title,
                compact ? TitleSize.s17 : TitleSize.s22,
                weight: FontWeight.w700,
              ),
              SizedBox(height: compact ? 36 : 22),
              if (compact)
                SizedBox(
                  width: double.infinity,
                  child: button(l10n.homeBegin, side.onContinue),
                )
              else
                button(l10n.homeBegin, side.onContinue),
            ],
          ),
        ),
        HomeKit() => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: compact
                  ? const EdgeInsets.fromLTRB(14, 13, 14, 0)
                  : const EdgeInsets.fromLTRB(22, 22, 22, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  label(l10n.homeKitConnected),
                  SizedBox(height: compact ? 1 : 5),
                  _Heading(
                    l10n.homeKitPieces(side.pieces),
                    compact ? TitleSize.s18 : TitleSize.s24,
                    weight: FontWeight.w700,
                  ),
                ],
              ),
            ),
            SizedBox(height: compact ? 7 : 15),
            const Expanded(child: BigDrumKitPicture()),
            Padding(
              padding: compact
                  ? const EdgeInsets.fromLTRB(14, 8, 14, 12)
                  : const EdgeInsets.fromLTRB(22, 16, 22, 18),
              child: Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: button(l10n.homeKitSetUp, side.onSetUp),
                    ),
                  ),
                  StatusDot(color: context.tokens.success, size: 12),
                ],
              ),
            ),
          ],
        ),
      },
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
                  playedDays.isEmpty
                      ? l10n.homeWeekNone
                      : l10n.homeWeekDays(playedDays.length),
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
