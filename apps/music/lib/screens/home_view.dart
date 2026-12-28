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
import '../components/discord_invitation.dart';
import '../components/drum_kit_picture.dart';
import '../components/ghost_block.dart';
import '../components/header_icon.dart';
import '../components/middle_c_picture.dart';
import '../components/piece_card.dart';
import '../components/player_controls.dart';
import '../components/progress_marks.dart';
import '../components/score_bar.dart';
import '../components/opening_staff.dart';
import '../components/state_panels.dart';
import '../components/streak_flame.dart';
import '../components/text_height.dart';
import '../components/waiting_pill.dart';
import '../l10n/gen/app_localizations.dart';
import '../state/home_pieces.dart' show PathStep;
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';

/// The opening notes of a piece, as `OpeningStaff` reads them. The staff stays
/// empty without them.
class HomeNotes {
  const HomeNotes({this.opening, this.drums = false, this.timeSignature});

  final String? opening;
  final bool drums;
  final String? timeSignature;
}

/// A piece under the big card: played already, or suggested.
sealed class HomeTile {
  const HomeTile({
    required this.title,
    required this.onPlay,
    this.notes = const HomeNotes(),
  });

  final String title;

  /// Null for a piece that is not on the device while offline: it is shown
  /// without a play button.
  final VoidCallback? onPlay;

  /// What its paper shows.
  final HomeNotes notes;
}

/// A played piece as the home shows it.
class HomePiece extends HomeTile {
  const HomePiece({
    required super.title,
    required this.score,
    required super.onPlay,
    this.composer = '',
    super.notes,
  });

  final String composer;

  /// Best score on the whole piece, 0 to 100. Null before the first one.
  final int? score;
}

/// An included piece the player has not played yet.
class HomeSuggestion extends HomeTile {
  const HomeSuggestion({
    required super.title,
    required this.level,
    required super.onPlay,
    super.notes,
  });

  final String level;
}

/// Who plays. A guest has no streak and no profile.
sealed class HomePlayer {
  const HomePlayer({required this.onSettings});

  final VoidCallback onSettings;
}

class HomeGuest extends HomePlayer {
  const HomeGuest({required this.onSignIn, required super.onSettings});

  final VoidCallback onSignIn;
}

class HomeMember extends HomePlayer {
  const HomeMember({
    required this.streak,
    required this.onStreak,
    required this.onProfile,
    required super.onSettings,
  });

  /// Null while it is not known.
  final int? streak;

  /// Opens the streak, from the flame of a phone or the week card elsewhere.
  final VoidCallback onStreak;
  final VoidCallback onProfile;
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
    this.step = PathStep.next,
  });

  /// The lesson, or that all of them are done.
  final String title;
  final PathStep step;

  /// Lessons done, out of those of the block.
  final int done;
  final int total;

  /// Opens the lesson, or the path once every lesson is done.
  final VoidCallback onContinue;

  String _label(AppLocalizations l10n) => switch (step) {
    PathStep.first => l10n.homeFirstLesson,
    PathStep.next => l10n.homeNextLesson,
    PathStep.finished => l10n.navPath,
  };

  String _action(AppLocalizations l10n) => switch (step) {
    PathStep.first => l10n.homeBegin,
    PathStep.next => l10n.continueLabel,
    PathStep.finished => l10n.homePathReview,
  };
}

class HomeKit extends HomeSide {
  const HomeKit({required this.connected, required this.onOpen, this.pieces});

  final bool connected;

  /// Pads and cymbals of the kit, when known.
  final int? pieces;

  /// Opens the setup of the kit, or how to connect it when it is not.
  final VoidCallback onOpen;
}

/// The home of a player who has played five pieces or more, without the places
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
    required this.player,
    this.offline = false,
    this.noneHere = false,
  });

  final HomePiece latest;

  /// The two pieces after the latest.
  final List<HomePiece> others;

  /// The three pieces after those, an included one in an empty slot.
  final List<HomeTile> replay;

  /// Null when there is no lesson to offer: its place goes to what is beside.
  final HomeSide? side;

  /// Days played this week, from 1 for Monday to 7.
  final Set<int> playedDays;
  final HomePlayer player;

  /// Says so in the header, in place of the community.
  final bool offline;

  /// Whether every piece played needs the network: [replay] then holds what can
  /// be played without it.
  final bool noneHere;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    Widget row(double paper) => _PieceRow(
      title: noneHere ? l10n.homePlayableNow : l10n.homeReplay,
      tiles: [
        for (final piece in replay)
          _PieceTile(piece: piece, paper: paper, discover: !noneHere),
      ],
    );
    final pair = _Pair(
      gap: compact ? Gaps.md : Gaps.xl,
      children: [for (final piece in others) _OtherCard(piece: piece)],
    );
    return _HomeFrame(
      title: l10n.homeLatest,
      offline: offline
          ? (compact ? l10n.homeOfflineKeptShort : l10n.homeOfflineKept)
          : null,
      player: player,
      topHeight: (width, side) => _LatestCard.heightFor(
        context,
        latest,
        _TwoColumns.mainWidth(context, width, side),
      ),
      column: (width) => [
        (
          _columnTopHeight(_LatestCard.heightFor(context, latest, width)),
          _LatestCard(piece: latest),
        ),
        (
          190 + 40 * _extraText(context),
          _Beside([for (final piece in others) _OtherCard(piece: piece)]),
        ),
        (_columnTilesHeight(context), row(_columnPaper)),
        (
          136 + 60 * _extraText(context),
          _Beside([
            if (side case final side?) _SideCard(side: side),
            _WeekCard(playedDays: playedDays, player: player),
          ]),
        ),
      ],
      top: (side) => _TwoColumns(
        side: side,
        main: _LatestCard(piece: latest),
        aside: pair,
      ),
      bottom: (side, paper, sideHeight) => _TwoColumns(
        side: side,
        main: row(paper),
        aside: compact
            ? switch (this.side) {
                null => null,
                final side => Padding(
                  padding: const EdgeInsets.only(top: Gaps.md),
                  child: _SideCard(side: side),
                ),
              }
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (this.side case final side?) ...[
                    SizedBox(
                      height: sideHeight,
                      child: _SideCard(side: side),
                    ),
                    const SizedBox(height: Gaps.lg),
                  ],
                  Expanded(
                    child: _WeekCard(playedDays: playedDays, player: player),
                  ),
                ],
              ),
      ),
    );
  }
}

/// The home while the pieces of the account arrive: their places, empty.
///
/// Drawings: `Refonte-accueil-provisoire-attente-*`.
class HomeWaitingView extends StatelessWidget {
  const HomeWaitingView({super.key, required this.player});

  final HomePlayer player;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    const tile = _WaitingCard();
    return Semantics(
      label: l10n.homeWaiting,
      liveRegion: true,
      container: true,
      explicitChildNodes: true,
      child: _HomeFrame(
        title: l10n.homeLatest,
        offline: null,
        community: false,
        player: player,
        column: (_) => [
          (_columnTopHeight(0), const _WaitingCard.latest()),
          (190, const _Beside([_WaitingCard.piece(), _WaitingCard.piece()])),
          (_columnTilesHeight(context), const _WaitingRow(paper: _columnPaper)),
          (136, const _Beside([tile, tile])),
        ],
        top: (side) => _TwoColumns(
          side: side,
          main: const _WaitingCard.latest(),
          aside: _Pair(
            gap: compact ? Gaps.md : Gaps.xl,
            children: const [_WaitingCard.piece(), _WaitingCard.piece()],
          ),
        ),
        bottom: (side, paper, sideHeight) => _TwoColumns(
          side: side,
          main: _WaitingRow(paper: paper),
          aside: compact
              ? const Padding(
                  padding: EdgeInsets.only(top: Gaps.md),
                  child: tile,
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: Gaps.lg,
                  children: [
                    SizedBox(height: sideHeight, child: tile),
                    const Expanded(child: tile),
                  ],
                ),
        ),
      ),
    );
  }
}

/// A card of the home whose content is on its way.
class _WaitingCard extends StatelessWidget {
  const _WaitingCard() : _content = null;

  /// The latest piece.
  const _WaitingCard.latest() : _content = _latest;

  /// Another piece played.
  const _WaitingCard.piece() : _content = _piece;

  final Widget Function({required bool compact})? _content;

  static Widget _latest({required bool compact}) => Padding(
    padding: compact
        ? const EdgeInsets.fromLTRB(16, 14, 14, 14)
        : const EdgeInsets.fromLTRB(28, 26, 24, 32),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        FractionallySizedBox(
          widthFactor: .38,
          child: GhostBlock(height: compact ? 16 : 24, radius: 8),
        ),
        Row(
          children: [
            Expanded(flex: 7, child: GhostBlock(height: compact ? 10 : 14)),
            const Spacer(flex: 2),
            GhostBlock(
              width: compact ? 124 : 176,
              height: compact ? 44 : 52,
              radius: 26,
            ),
          ],
        ),
      ],
    ),
  );

  static Widget _piece({required bool compact}) {
    final texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: compact ? 12 : 24,
      children: [
        FractionallySizedBox(
          widthFactor: compact ? .9 : .52,
          child: GhostBlock(height: compact ? 12 : 16, radius: 8),
        ),
        FractionallySizedBox(
          widthFactor: compact ? .6 : .42,
          child: GhostBlock(height: compact ? 10 : 12, radius: 6),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.all(Gaps.sm),
      child: compact
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const GhostBlock(width: 104, radius: 10),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 4, 0),
                    child: texts,
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Expanded(child: GhostBlock(radius: 16)),
                SizedBox(
                  height: 96,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 18, 12, 0),
                    child: texts,
                  ),
                ),
              ],
            ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      Card(child: _content?.call(compact: context.metrics.compact));
}

/// The three pieces under the cards, on their way: their papers and names.
class _WaitingRow extends StatelessWidget {
  const _WaitingRow({required this.paper});

  final double paper;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final tile = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: compact ? 8 : 14,
      children: [
        GhostBlock(
          width: double.infinity,
          height: paper,
          radius: compact ? 10 : 16,
          onPage: true,
        ),
        FractionallySizedBox(
          widthFactor: .62,
          child: GhostBlock(height: compact ? 10 : 14, radius: 6, onPage: true),
        ),
      ],
    );
    return Padding(
      padding: EdgeInsets.only(top: compact ? 40 : 50),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: compact ? 10 : 16,
        children: [for (var i = 0; i < 3; i++) Expanded(child: tile)],
      ),
    );
  }
}

/// The home of a player who has played fewer than five pieces on this instrument
/// (change: restyle-music-app): the latest one or an invitation, the first
/// lesson or the kit, and three pieces to play.
///
/// Drawings: `Refonte-accueil-provisoire-vide-*`,
/// `Refonte-accueil-provisoire-un-morceau-*`,
/// `Refonte-accueil-provisoire-trois-morceaux-*`, and those of the drums.
class FirstPiecesView extends StatelessWidget {
  const FirstPiecesView({
    super.key,
    this.latest,
    required this.pieces,
    required this.side,
    required this.playedDays,
    required this.player,
    required this.onChoose,
    this.offline = false,
  });

  /// Null while nothing is played.
  final HomePiece? latest;

  /// The other pieces played, then included ones.
  final List<HomeTile> pieces;

  /// Null when there is no lesson to offer: its place goes to what is beside.
  final HomeSide? side;
  final Set<int> playedDays;
  final HomePlayer player;

  /// Opens the catalogue.
  final VoidCallback onChoose;
  final bool offline;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final latest = this.latest;
    final invitation = EmptyState(
      title: l10n.homeFirstPiece,
      text: compact ? l10n.homeFirstPieceShort : l10n.homeFirstPieceText,
      small: true,
      actions: [
        FilledButton.icon(
          onPressed: onChoose,
          icon: const Icon(Icons.search),
          label: Text(l10n.homeChoose),
        ),
      ],
    );
    final week = 120 + 20 * _extraText(context);
    return _HomeFrame(
      title: latest == null ? l10n.homeWelcome : l10n.homeLatest,
      offline: switch ((offline, latest != null, compact)) {
        (false, _, _) => null,
        (_, true, true) => l10n.homeOfflineKeptShort,
        (_, true, false) => l10n.homeOfflineKept,
        (_, false, true) => l10n.homeOfflinePlayShort,
        (_, false, false) => l10n.homeOfflinePlay,
      },
      player: player,
      // The button of the invitation is never cut, nor are the staff and the
      // picture of the cards crushed: the page gets taller.
      topHeight: (width, side) => math.max(
        latest != null
            ? _LatestCard.heightFor(
                context,
                latest,
                _TwoColumns.mainWidth(context, width, side),
              )
            : invitation.heightFor(
                context,
                // A phone without a lesson has nothing beside.
                compact && this.side == null
                    ? width
                    : _TwoColumns.mainWidth(context, width, side),
                action: l10n.homeChoose,
              ),
        _asideHeight(context, _TwoColumns._sideWidth(width, side), week),
      ),
      column: (width) => [
        (
          _columnTopHeight(
            latest != null
                ? _LatestCard.heightFor(context, latest, width)
                : invitation.heightFor(context, width, action: l10n.homeChoose),
          ),
          latest != null ? _LatestCard(piece: latest) : invitation,
        ),
        if (side case final side?)
          (
            math.max(230, _FirstSideCard.heightFor(context, side, width)),
            _FirstSideCard(side: side),
          ),
        (week, _week()),
        (
          _columnTilesHeight(context),
          _PieceRow(
            title: latest == null ? l10n.homeStart : l10n.homeAlso,
            tiles: [
              for (final piece in pieces)
                // Only its level holds under a piece to discover.
                _PieceTile(piece: piece, paper: _columnPaper, discover: false),
            ],
          ),
        ),
      ],
      top: (side) => _TwoColumns(
        side: side,
        main: latest != null ? _LatestCard(piece: latest) : invitation,
        aside: _aside(context, week),
      ),
      bottom: (_, paper, _) => _PieceRow(
        title: latest == null ? l10n.homeStart : l10n.homeAlso,
        wide: true,
        tiles: [
          for (final piece in pieces)
            _PieceTile(
              piece: piece,
              paper: paper + (compact ? 2 : 0),
              wide: true,
              // On the first day the title of the row says it already.
              discover: latest != null,
            ),
        ],
      ),
    );
  }

  Widget _week() => _WeekCard(playedDays: playedDays, player: player);

  /// On a phone the page is always tall enough for the picture.
  double _asideHeight(BuildContext context, double width, double week) {
    final side = this.side;
    if (side == null || context.metrics.compact) return 0;
    return _FirstSideCard.heightFor(context, side, width) + Gaps.xl + week;
  }

  /// The lesson and the week, beside the main card.
  Widget? _aside(BuildContext context, double week) {
    final compact = context.metrics.compact;
    final side = this.side;
    if (side == null) return compact ? null : _week();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Gaps.xl,
      children: [
        Expanded(child: _FirstSideCard(side: side)),
        if (!compact) SizedBox(height: week, child: _week()),
      ],
    );
  }
}

/// The end of the header of a phone. Elsewhere the week card and the rail hold
/// what it leads to.
List<Widget> _playerActions(BuildContext context, HomePlayer player) {
  final l10n = AppLocalizations.of(context);
  return [
    ...switch (player) {
      HomeGuest(:final onSignIn) => [
        // The invitation keeps its place, a flame there or not.
        const SizedBox(width: 30),
        HeaderIcon(
          key: const Key('home-sign-in'),
          icon: Icons.login,
          label: l10n.signIn,
          onTap: onSignIn,
        ),
      ],
      HomeMember(:final streak, :final onStreak, :final onProfile) => [
        StreakFlame(
          key: const Key('home-streak'),
          days: streak,
          semanticLabel: streak == null
              ? l10n.streakSheetTitle
              : l10n.streakChipTooltip(streak),
          onPressed: onStreak,
        ),
        HeaderIcon(
          key: const Key('home-profile'),
          icon: Icons.person,
          label: l10n.accountProfile,
          onTap: onProfile,
        ),
      ],
    },
    HeaderIcon(
      key: const Key('home-settings'),
      icon: Icons.settings,
      label: l10n.settingsTitle,
      onTap: player.onSettings,
    ),
  ];
}

/// How much taller than usual the player's text size is, 0 when it is not.
double _extraText(BuildContext context) =>
    math.max(0, MediaQuery.textScalerOf(context).scale(10) / 10 - 1);

/// The height of the first card when the home is in one column.
double _columnTopHeight(double needed) => math.max(290, needed);

/// The paper of the small pieces when the home is in one column.
const _columnPaper = 116.0;

/// The title of their row and what goes with them, in one column.
double _columnTilesHeight(BuildContext context) =>
    50 + _columnPaper + _tileFoot(context) + 20 * _extraText(context);

/// Fills the height it is given, and scrolls when it is lower than [minHeight],
/// which receives the width inside [padding].
class _FillOrScroll extends StatelessWidget {
  const _FillOrScroll({
    required this.minHeight,
    required this.padding,
    required this.child,
  });

  final double Function(double width) minHeight;
  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      child: SizedBox(
        height: math.max(
          box.maxHeight,
          minHeight(box.maxWidth - padding.horizontal),
        ),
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
    required this.player,
    this.community = true,
    this.topHeight,
    required this.column,
    required this.top,
    required this.bottom,
  });

  final String title;

  /// What to say while offline, null when online.
  final String? offline;
  final HomePlayer player;

  /// Whether the invitation of the community has its place.
  final bool community;

  /// Discord cannot open offline.
  bool get _invites => community && offline == null;

  /// What the top needs to show everything, when it may be more than usual.
  /// Receives the width of the page and that of the column on the side.
  final double Function(double width, double side)? topHeight;

  /// What to show one under the other, each with the height it needs, on a page
  /// too narrow for two columns. The first one takes the height that is left.
  /// Receives the width of the page.
  final List<(double, Widget)> Function(double width) column;

  /// Receives the width of the column on the side.
  final Widget Function(double side) top;

  /// Receives the width of the column on the side, the height of the paper of a
  /// piece, and that of the card on the side.
  final Widget Function(double side, double paper, double sideHeight) bottom;

  static const _titleHeight = 58.5;

  /// A page narrower than this has no room for two columns: a small tablet held
  /// upright, beside the menu.
  static const _twoColumnsFrom = 520.0;

  @override
  Widget build(BuildContext context) =>
      context.metrics.compact ? _phone(context) : _large(context);

  Widget get _title => SizedBox(
    height: _titleHeight,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Gaps.lg,
      children: [
        if (offline == null)
          Expanded(child: _Heading(title, TitleSize.s32))
        else ...[
          _Heading(title, TitleSize.s32),
          Expanded(child: _OfflineChip(offline!, Alignment.topRight)),
        ],
      ],
    ),
  );

  /// Drawings: `Refonte-accueil-debout-*`.
  Widget _oneColumn(BuildContext context, EdgeInsets padding, double width) {
    final parts = [
      ...column(width),
      if (_invites)
        (
          math.max(56.0, DiscordInvitation.homeHeightFor(context, width)),
          const DiscordInvitation.home(),
        ),
    ];
    const gap = Gaps.xl;
    return _FillOrScroll(
      minHeight: (_) =>
          padding.vertical +
          _titleHeight +
          parts.fold(-gap, (sum, part) => sum + part.$1 + gap),
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _title,
          Expanded(child: parts.first.$2),
          for (final (height, part) in parts.skip(1)) ...[
            const SizedBox(height: gap),
            SizedBox(height: height, child: part),
          ],
        ],
      ),
    );
  }

  Widget _large(BuildContext context) {
    final inset = MediaQuery.paddingOf(context);
    final tall = MediaQuery.sizeOf(context).height >= 1000;
    final side = tall ? 368.0 : 380.0;
    final extra = _extraText(context);
    final padding = EdgeInsets.fromLTRB(
      tall ? 28 : 32,
      inset.top + (tall ? 17.5 : 25.5),
      tall ? 24 : 32,
      tall ? 42 : 28,
    );
    final (gap, foot, invitation) = tall
        ? (32.0, 22.0, 56.0)
        : (22.0, 12.0, 50.0);
    final bottomHeight = (tall ? 288 : 268) + 60 * extra;
    // Higher when a larger text or a narrower window adds lines to it.
    double invited(double width) => _invites
        ? math.max(invitation, DiscordInvitation.homeHeightFor(context, width))
        : invitation;
    final twoColumns = _FillOrScroll(
      minHeight: (width) => math.max(
        780 + inset.top + 200 * extra + invited(width) - invitation,
        padding.vertical +
            _titleHeight +
            (topHeight?.call(width, side) ?? 0) +
            gap +
            bottomHeight +
            foot +
            invited(width),
      ),
      padding: padding,
      child: LayoutBuilder(
        builder: (context, box) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _title,
            Expanded(child: top(side)),
            SizedBox(height: gap),
            SizedBox(
              height: bottomHeight,
              child: bottom(
                side,
                tall ? 148 : 116,
                (tall ? 152 : 132) + 60 * extra,
              ),
            ),
            SizedBox(height: foot),
            // Its place stays when it is absent, as drawn.
            SizedBox(
              height: invited(box.maxWidth),
              child: _invites ? const DiscordInvitation.home() : null,
            ),
          ],
        ),
      ),
    );
    return LayoutBuilder(
      builder: (context, page) {
        final width = page.maxWidth - padding.horizontal;
        return width < _twoColumnsFrom
            ? _oneColumn(context, padding, width)
            : twoColumns;
      },
    );
  }

  Widget _phone(BuildContext context) {
    const side = 278.0;
    const header = 42.0;
    final padding = EdgeInsets.fromLTRB(
      Gaps.lg,
      Gaps.xs,
      math.max(MediaQuery.paddingOf(context).right + Gaps.sm, Gaps.lg),
      14,
    );
    final bottomHeight = math.max(
      144 + 60 * _extraText(context),
      isTextEnlarged(context) ? 198.0 : 0.0,
    );
    return _FillOrScroll(
      minHeight: (width) => [
        426 + 240 * _extraText(context),
        // What the cards hold when their larger texts take several lines.
        if (isTextEnlarged(context)) 574.0,
        if (topHeight case final needed?)
          padding.vertical + header + needed(width, side) + bottomHeight,
      ].reduce(math.max),
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: header,
            // Of a fixed height, and full when offline: its texts then grow as
            // little as those of the rail.
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: offline == null ? double.infinity : 1.15,
              child: Row(
                spacing: 11,
                children: [
                  if (offline case final text?) ...[
                    _Heading(title, TitleSize.s20),
                    Expanded(child: _OfflineChip(text)),
                  ] else
                    Expanded(child: _Heading(title, TitleSize.s20)),
                  if (_invites) const DiscordInvitation.homeHeader(),
                  ..._playerActions(context, player),
                ],
              ),
            ),
          ),
          Expanded(child: top(side)),
          SizedBox(height: bottomHeight, child: bottom(side, 44, 132)),
        ],
      ),
    );
  }
}

/// What the rest of the header leaves to the offline notice. When the whole
/// sentence does not hold there, only its first words are shown.
class _OfflineChip extends StatelessWidget {
  const _OfflineChip(this.text, [this.alignment = Alignment.centerRight]);

  final String text;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => Align(
    alignment: alignment,
    child: LayoutBuilder(
      builder: (context, box) => StatusChip.fits(context, text, box.biggest)
          ? StatusChip(label: text, icon: Icons.wifi_off)
          : Semantics(
              label: text,
              excludeSemantics: true,
              // Smaller rather than cut, on the smallest screens with larger
              // texts.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: StatusChip(
                  label: AppLocalizations.of(context).homeOffline,
                  icon: Icons.wifi_off,
                ),
              ),
            ),
    ),
  );
}

class _TwoColumns extends StatelessWidget {
  const _TwoColumns({
    required this.main,
    required this.aside,
    required this.side,
  });

  final Widget main;

  /// The main part takes the whole width without it.
  final Widget? aside;
  final double side;

  static double _gap(BuildContext context) =>
      context.metrics.compact ? Gaps.md : Gaps.xl;

  /// A narrower screen than the drawn ones narrows both columns.
  static double _sideWidth(double width, double side) =>
      math.min(side, width * .4);

  /// The width of the main part, beside a column of [side].
  static double mainWidth(BuildContext context, double width, double side) =>
      width - _gap(context) - _sideWidth(width, side);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: main),
        if (aside case final aside?) ...[
          SizedBox(width: _gap(context)),
          SizedBox(width: _sideWidth(box.maxWidth, side), child: aside),
        ],
      ],
    ),
  );
}

/// Cards of the same width, side by side.
class _Beside extends StatelessWidget {
  const _Beside(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: Gaps.xl,
    children: [for (final child in children) Expanded(child: child)],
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
  const _Heading(
    this.text,
    this.size, {
    this.weight = FontWeight.w800,
    this.lines = 1,
  });

  final String text;
  final TitleSize size;
  final FontWeight weight;

  /// See [_FittingText.lines].
  final int lines;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: _FittingText(
      text,
      style: context.type.title(size, weight: weight),
      lines: lines,
    ),
  );
}

/// One line of text, as large as the player asked for while it fits, and never
/// under the drawn size. At the usual text size it is cut beyond the line.
class _FittingText extends StatelessWidget {
  const _FittingText(this.text, {required this.style, this.lines = 1});

  final String text;
  final TextStyle style;

  /// How many it may take on a phone, at the drawn size, when the player asked
  /// for larger texts.
  final int lines;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final asked = MediaQuery.textScalerOf(context);
      double width(TextScaler scaler) =>
          textLineSize(context, text, style, scaler: scaler).width;
      Text shown(TextScaler scaler, [int lines = 1]) => Text(
        text,
        maxLines: lines,
        overflow: TextOverflow.ellipsis,
        textScaler: scaler,
        style: style,
      );
      if (!isTextEnlarged(context) || width(asked) <= box.maxWidth) {
        return shown(asked);
      }
      final drawn = width(TextScaler.noScaling);
      if (drawn > box.maxWidth) {
        return shown(TextScaler.noScaling, context.metrics.compact ? lines : 1);
      }
      // The space between the letters does not grow with them.
      final share = (box.maxWidth - drawn) / (width(asked) - drawn);
      final size = style.fontSize!;
      return shown(
        TextScaler.linear(1 + share * (asked.scale(size) / size - 1)),
      );
    },
  );
}

/// The piece played last, on paper.
///
/// Drawings: the homes above, and `Refonte-accueil-carte-petits-formats-*` for the
/// narrower widths.
class _LatestCard extends StatelessWidget {
  const _LatestCard({required this.piece});

  final HomePiece piece;

  static EdgeInsets _padding(BuildContext context) => context.metrics.compact
      ? const EdgeInsets.fromLTRB(16, 8, 14, 14)
      : const EdgeInsets.fromLTRB(28, 13.5, 24, 32);

  /// The height it needs on the larger screens, in a column of [width], for its
  /// staff to stay readable. A phone is always high enough.
  static double heightFor(BuildContext context, HomePiece piece, double width) {
    if (context.metrics.compact) return 0;
    const staff = 100.0;
    final padding = _padding(context);
    final inside = width - padding.horizontal;
    return padding.vertical +
        _LatestHeading.heightFor(context, piece, inside) +
        staff +
        _LatestFoot.heightFor(context, piece, inside);
  }

  @override
  Widget build(BuildContext context) => PaperSurface(
    radius: context.metrics.card,
    padding: _padding(context),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _LatestHeading(piece),
        Expanded(child: _Staff(piece.notes, big: true)),
        _LatestFoot(piece),
      ],
    ),
  );
}

/// The title with its composer beside it. On the larger screens the composer
/// goes under the title when one line does not hold both.
class _LatestHeading extends StatelessWidget {
  const _LatestHeading(this.piece);

  final HomePiece piece;

  static const _gap = 24.0;

  static TextStyle _title(BuildContext context) =>
      context.type.title(TitleSize.s32, weight: FontWeight.w800);

  static TextStyle _composer(BuildContext context) =>
      context.type.muted(TextSize.s16, weight: FontWeight.w500);

  static bool _onOneLine(BuildContext context, HomePiece piece, double width) =>
      textLineSize(context, piece.title, _title(context)).width +
          _gap +
          textLineSize(context, piece.composer, _composer(context)).width <=
      width;

  static double heightFor(BuildContext context, HomePiece piece, double width) {
    final title = textLineSize(context, piece.title, _title(context)).height;
    return _onOneLine(context, piece, width)
        ? title
        : title +
              textLineSize(context, piece.composer, _composer(context)).height;
  }

  @override
  Widget build(BuildContext context) {
    if (context.metrics.compact) {
      return _row(14, [
        Flexible(child: _Heading(piece.title, TitleSize.s20, lines: 2)),
        Flexible(
          child: _FittingText(
            piece.composer,
            lines: 2,
            style: context.type.muted(TextSize.s13, weight: FontWeight.w500),
          ),
        ),
      ]);
    }
    final texts = [
      _Heading(piece.title, TitleSize.s32),
      _FittingText(piece.composer, style: _composer(context)),
    ];
    return LayoutBuilder(
      builder: (context, box) => _onOneLine(context, piece, box.maxWidth)
          ? _row(_gap, texts)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: texts,
            ),
    );
  }

  Widget _row(double gap, List<Widget> texts) => Row(
    crossAxisAlignment: CrossAxisAlignment.baseline,
    textBaseline: TextBaseline.alphabetic,
    spacing: gap,
    children: texts,
  );
}

/// The score and the button that resumes the piece. On the larger screens the
/// button goes under the score when one line does not hold both.
class _LatestFoot extends StatelessWidget {
  const _LatestFoot(this.piece);

  final HomePiece piece;

  static const _scoreWidth = 88.0;

  /// A shorter bar no longer reads as one.
  static const _shortestBar = 64.0;
  static const _between = Gaps.md;

  static bool _onOneLine(BuildContext context, HomePiece piece, double width) {
    final l10n = AppLocalizations.of(context);
    double line(String text, TextStyle style, [TextScaler? scaler]) =>
        textLineSize(context, text, style, scaler: scaler).width;
    final score = piece.score != null
        ? _scoreWidth + _shortestBar
        : line(
            l10n.homeNoScore,
            _NoScore.styleOf(context, TextSize.s20),
            TextScaler.noScaling,
          );
    final action = piece.onPlay == null
        ? _WhenBackOnline.widthOf(context)
        // The padding of the button, its icon and the space after it.
        : 2 * 24 +
              24 +
              8 +
              line(
                l10n.homeResume,
                context.type.text(
                  ButtonSize.medium.of(context.metrics).$2,
                  weight: FontWeight.w700,
                ),
              );
    return score + Gaps.lg + action <= width;
  }

  static double heightFor(BuildContext context, HomePiece piece, double width) {
    final button = math.max(
      ButtonSize.medium.of(context.metrics).$1,
      heightForText(context, 40),
    );
    if (_onOneLine(context, piece, width)) return button;
    return textLineSize(
          context,
          '0',
          context.type.title(TitleSize.s32, weight: FontWeight.w800),
        ).height +
        _between +
        button;
  }

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final score = switch (piece.score) {
      final score? => Row(
        children: [
          SizedBox(
            width: compact ? 56 : _scoreWidth,
            child: _Score(
              score,
              compact ? TitleSize.s22 : TitleSize.s32,
              weight: FontWeight.w800,
            ),
          ),
          Expanded(child: _Bar(score, height: compact ? 10 : 14)),
        ],
      ),
      null => _NoScore(compact ? TextSize.s15 : TextSize.s20),
    };
    final action = piece.onPlay == null
        ? const _WhenBackOnline()
        : ButtonScale(
            size: ButtonSize.medium,
            child: FilledButton.icon(
              key: const Key('home-latest'),
              onPressed: piece.onPlay,
              icon: const Icon(Icons.play_arrow),
              label: Text(AppLocalizations.of(context).homeResume),
            ),
          );
    Widget line(Widget action) => Row(
      children: [
        Expanded(child: score),
        SizedBox(width: compact ? 6 : Gaps.lg),
        action,
      ],
    );
    if (compact) {
      return LayoutBuilder(
        builder: (context, box) => line(
          ConstrainedBox(
            // Larger texts take two lines there, and leave the score its place.
            constraints: BoxConstraints(maxWidth: box.maxWidth * .56),
            child: action,
          ),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, box) => _onOneLine(context, piece, box.maxWidth)
          ? line(action)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: _between,
              children: [score, action],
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
  const _Bar(this.score, {this.height});

  final int score;
  final double? height;

  @override
  Widget build(BuildContext context) => ScoreBar(
    value: score / 100,
    height: height,
    // Without the places, no score is called mastered.
    masteredAt: double.infinity,
    semanticLabel: AppLocalizations.of(context).homeScoreSpoken(score),
  );
}

/// In place of the percentage and its bar.
class _NoScore extends StatelessWidget {
  const _NoScore(this.size);

  final TextSize size;

  static TextStyle styleOf(BuildContext context, TextSize size) =>
      context.type.muted(size, weight: FontWeight.w600);

  @override
  Widget build(BuildContext context) => _FittingText(
    AppLocalizations.of(context).homeNoScore,
    lines: 2,
    style: styleOf(context, size),
  );
}

/// The opening notes on a paper that is already there.
class _Staff extends StatelessWidget {
  const _Staff(this.notes, {this.big = false});

  final HomeNotes notes;

  /// On the big card.
  final bool big;

  @override
  Widget build(BuildContext context) => OpeningStaff(
    openingNotes: notes.opening,
    drums: notes.drums,
    timeSignature: notes.timeSignature,
    space: switch ((context.metrics.compact, big)) {
      (true, false) => notes.drums ? 5 : 4.4,
      (true, true) => 11,
      (false, false) => 8.2,
      // Drums as drawn. The drawn piano piece has two staves, the notes sent
      // with a piece have one.
      (false, true) => notes.drums ? 23.5 : 18,
    },
    radius: 0,
    // The small papers of a phone, as drawn.
    atMost: context.metrics.compact && !big ? 3 : null,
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
      child: _Staff(piece.notes),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Gaps.sm),
        child: compact
            ? LayoutBuilder(
                builder: (context, box) => Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      // As drawn. A narrower or a higher card leaves the width
                      // to its texts and its button.
                      width: math.min(
                        box.maxHeight * 104 / 96,
                        box.maxWidth * .4,
                      ),
                      child: paper,
                    ),
                    Expanded(child: _phoneSide(context)),
                  ],
                ),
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
              if (piece.score case final score?) ...[
                SizedBox(
                  width: 52,
                  child: _Score(score, TitleSize.s18, weight: FontWeight.w700),
                ),
                Expanded(child: _Bar(score)),
              ] else
                const Expanded(child: _NoScore(TextSize.s15)),
              const SizedBox(width: Gaps.lg),
              if (piece.onPlay case final onPlay?)
                DiscButton(
                  icon: Icons.play_arrow,
                  label: AppLocalizations.of(
                    context,
                  ).homeResumePiece(piece.title),
                  onPressed: onPlay,
                  size: 48,
                  behind: context.tokens.surface,
                )
              else
                const _NeedsNetwork(),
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
          child: _Heading(
            piece.title,
            TitleSize.s15,
            weight: FontWeight.w700,
            lines: 2,
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: Gaps.xs),
          child: Row(
            children: [
              if (piece.score case final score?) ...[
                SizedBox(
                  width: 38,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: ExcludeSemantics(
                      child: Text(
                        AppLocalizations.of(context).homeScore(score),
                        style: context.type.muted(
                          TextSize.s13,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(child: _Bar(score)),
              ] else
                const Expanded(child: _NoScore(TextSize.s13)),
            ],
          ),
        ),
        const Spacer(),
        if (piece.onPlay == null)
          const _NeedsNetwork()
        else
          ButtonScale(
            size: ButtonSize.small,
            child: ElevatedButton.icon(
              onPressed: piece.onPlay,
              icon: const Icon(Icons.play_arrow),
              label: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(AppLocalizations.of(context).navPlay),
              ),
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
    this.wide = false,
  });

  final String title;
  final List<Widget> tiles;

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
                  lines: 2,
                ),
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

/// Under the paper of a [_PieceTile]. On a phone, larger texts may take several
/// lines there, at the drawn size.
double _tileFoot(BuildContext context) {
  final extra = 40 * _extraText(context);
  if (!context.metrics.compact) return 58 + extra;
  return isTextEnlarged(context) ? math.max(110, 42 + extra) : 42;
}

/// A piece on its paper, with its name and a line below.
class _PieceTile extends StatelessWidget {
  const _PieceTile({
    required this.piece,
    required this.paper,
    this.wide = false,
    this.discover = true,
  });

  final HomeTile piece;

  /// Height of the paper.
  final double paper;
  final bool wide;

  /// Says that a suggested piece is to be discovered.
  final bool discover;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final piece = this.piece;
    final onPlay = piece.onPlay;
    final l10n = AppLocalizations.of(context);
    final label = piece is HomePiece
        ? l10n.homeReplayPiece(piece.title)
        : l10n.homePlayPiece(piece.title);
    final indent = wide ? 2.0 : 0.0;
    final titleSize = switch ((compact, wide)) {
      (true, false) => TitleSize.s13,
      (true, true) => TitleSize.s14,
      (false, false) => TitleSize.s17,
      (false, true) => TitleSize.s18,
    };
    // The button overflows the paper by 22 on the larger screens.
    return GestureDetector(
      onTap: onPlay,
      excludeFromSemantics: true,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        height: paper + _tileFoot(context),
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
                      Expanded(child: _Staff(piece.notes)),
                      if (compact && onPlay != null)
                        Builder(
                          builder: (context) => DiscButton(
                            icon: Icons.play_arrow,
                            label: label,
                            onPressed: onPlay,
                            size: wide ? 32 : 30,
                            behind: context.tokens.paper,
                          ),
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
                  _Heading(
                    piece.title,
                    titleSize,
                    weight: FontWeight.w700,
                    lines: 2,
                  ),
                  switch (piece) {
                    HomePiece() => _ReplayScore(piece: piece, light: wide),
                    HomeSuggestion(:final level) => _FittingText(
                      discover ? '${l10n.homeDiscover} · $level' : level,
                      lines: 2,
                      style: context.type.muted(
                        compact ? TextSize.s12 : TextSize.s14,
                        weight: wide ? FontWeight.w400 : FontWeight.w600,
                      ),
                    ),
                  },
                ],
              ),
            ),
            if (!compact && onPlay != null)
              Positioned(
                right: wide ? 4 : 2,
                top: paper - (wide ? 32 : 30),
                child: DiscButton(
                  icon: Icons.play_arrow,
                  label: label,
                  onPressed: onPlay,
                  size: 48,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The best score of a piece to replay, and whether it needs the network.
class _ReplayScore extends StatelessWidget {
  const _ReplayScore({required this.piece, required this.light});

  final HomePiece piece;
  final bool light;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final absent = piece.onPlay == null;
    final score = piece.score;
    final shown = score == null ? l10n.homeNoScore : l10n.homeScore(score);
    final spoken = score == null
        ? l10n.homeNoScore
        : l10n.homeScoreSpoken(score);
    return Semantics(
      label: absent ? '$spoken, ${l10n.homeNeedsNetwork}' : spoken,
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
            child: _FittingText(
              absent ? '$shown · ${l10n.homeNeedsNetwork}' : shown,
              lines: 4,
              style: context.type.muted(
                compact ? TextSize.s12 : TextSize.s14,
                weight: light ? FontWeight.w400 : FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// In place of the button of the big card, for a piece that is not on the
/// device.
class _WhenBackOnline extends StatelessWidget {
  const _WhenBackOnline();

  static const _gap = 8.0;

  static double _padding(BuildContext context) =>
      context.metrics.compact ? 14 : 24;
  static double _icon(BuildContext context) =>
      context.metrics.compact ? 18 : 22;
  static TextStyle _style(BuildContext context) => context.type.text(
    context.metrics.compact ? TextSize.s14 : TextSize.s17,
    weight: FontWeight.w600,
  );

  /// The width it takes on one line.
  static double widthOf(BuildContext context) =>
      2 * _padding(context) +
      _icon(context) +
      _gap +
      textLineSize(
        context,
        AppLocalizations.of(context).homeWhenBackOnline,
        _style(context),
      ).width;

  @override
  Widget build(BuildContext context) => WaitingPill(
    height: ButtonSize.medium.of(context.metrics).$1,
    padding: _padding(context),
    gap: _gap,
    background: context.tokens.accentSoft,
    icon: Icon(
      Icons.wifi_off,
      size: _icon(context),
      color: context.tokens.text,
    ),
    label: _FittingText(
      AppLocalizations.of(context).homeWhenBackOnline,
      lines: 2,
      style: _style(context),
    ),
  );
}

/// In place of the button of a smaller card.
class _NeedsNetwork extends StatelessWidget {
  const _NeedsNetwork();

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final text = AppLocalizations.of(context).homeWithNetwork;
    final icon = Icon(
      Icons.wifi_off,
      size: context.metrics.compact ? 18 : 24,
      color: tokens.leftHand,
      semanticLabel: context.metrics.compact ? null : text,
    );
    return context.metrics.compact
        ? WaitingPill(
            height: ButtonSize.small.of(context.metrics).$1,
            padding: Gaps.sm,
            gap: 6,
            background: tokens.raised,
            icon: icon,
            label: _FittingText(
              text,
              lines: 2,
              style: context.type.muted(TextSize.s13, weight: FontWeight.w700),
            ),
          )
        : CircleAvatar(radius: 24, backgroundColor: tokens.raised, child: icon);
  }
}

/// The taller card of the first day: the first lesson, or the kit.
class _FirstSideCard extends StatelessWidget {
  const _FirstSideCard({required this.side});

  final HomeSide side;

  /// Under this height the staff and the kit can no longer be read.
  static const _picture = 84.0;

  static const _lessonPadding = EdgeInsets.fromLTRB(22, 22, 22, 16);
  static const _kitTop = EdgeInsets.fromLTRB(22, 22, 22, 0);
  static const _kitBottom = EdgeInsets.fromLTRB(22, 16, 22, 18);

  static String _action(AppLocalizations l10n, HomeSide side) => switch (side) {
    HomeLesson() => side._action(l10n),
    HomeKit(connected: true) => l10n.homeKitSetUp,
    HomeKit() => l10n.homeKitHow,
  };

  /// The lowest card of this [width] that leaves its picture readable, on a
  /// tablet or a computer: its texts take one line each there.
  static double heightFor(BuildContext context, HomeSide side, double width) {
    double line(TextStyle style) => textLineSize(context, '', style).height;
    final texts =
        line(context.type.muted(TextSize.s14, weight: FontWeight.w600)) +
        line(
          context.type.title(switch (side) {
            HomeLesson() => TitleSize.s22,
            HomeKit() => TitleSize.s24,
          }, weight: FontWeight.w700),
        );
    final (button, label) = ButtonSize.small.of(context.metrics);
    return _picture +
        texts +
        math.max(
          button,
          textHeightIn(
            context,
            _action(AppLocalizations.of(context), side),
            context.type.text(label, weight: FontWeight.w700),
            // The margins of the card and of the button, and the dot of the kit.
            width - 44 - 48 - (side is HomeKit ? 12 : 0),
          ),
        ) +
        switch (side) {
          HomeLesson() => _lessonPadding.vertical + 12 + 22,
          HomeKit() => _kitTop.vertical + 5 + 15 + _kitBottom.vertical,
        };
  }

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final l10n = AppLocalizations.of(context);
    final side = this.side;
    final action = _action(l10n, side);
    Widget label(String text) => _FittingText(
      text,
      lines: 2,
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
              : _lessonPadding,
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
              label(side._label(l10n)),
              _Heading(
                side.title,
                compact ? TitleSize.s17 : TitleSize.s22,
                weight: FontWeight.w700,
                lines: 2,
              ),
              SizedBox(height: compact ? 36 : 22),
              if (compact)
                SizedBox(
                  width: double.infinity,
                  child: button(action, side.onContinue),
                )
              else
                button(action, side.onContinue),
            ],
          ),
        ),
        HomeKit() => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: compact
                  ? const EdgeInsets.fromLTRB(14, 13, 14, 0)
                  : _kitTop,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  label(
                    side.connected
                        ? l10n.homeKitConnected
                        : l10n.homeKitUnplugged,
                  ),
                  SizedBox(height: compact ? 1 : 5),
                  _Heading(
                    switch (side.pieces) {
                      final pieces? when side.connected => l10n.homeKitPieces(
                        pieces,
                      ),
                      _ => l10n.homeKit,
                    },
                    compact ? TitleSize.s18 : TitleSize.s24,
                    weight: FontWeight.w700,
                    lines: 2,
                  ),
                ],
              ),
            ),
            SizedBox(height: compact ? 7 : 15),
            const Expanded(child: BigDrumKitPicture()),
            Padding(
              padding: compact
                  ? const EdgeInsets.fromLTRB(14, 8, 14, 12)
                  : _kitBottom,
              child: Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: button(action, side.onOpen),
                    ),
                  ),
                  StatusDot(
                    color: _kitColor(context, side),
                    size: 12,
                    ringed: false,
                  ),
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
        side._label(l10n),
        side.title,
        side._action(l10n),
        side.onContinue,
      ),
      HomeKit(connected: true) => (
        compact ? l10n.homeKitConnectedShort : l10n.homeKitConnected,
        l10n.homeKit,
        compact ? l10n.homeKitSetUpShort : l10n.homeKitSetUp,
        side.onOpen,
      ),
      HomeKit() => (
        compact ? l10n.homeKitUnpluggedShort : l10n.homeKitUnplugged,
        l10n.homeKit,
        l10n.homeKitHelp,
        side.onOpen,
      ),
    };
    final button = ButtonScale(
      size: ButtonSize.small,
      child: ElevatedButton(
        key: side is HomeKit ? const Key('home-kit') : null,
        onPressed: onAction,
        child: Text(action),
      ),
    );
    return Card(
      child: Stack(
        children: [
          if (side is HomeKit)
            Positioned.fill(
              right: compact ? 0 : 8,
              child: LayoutBuilder(
                // A narrower card than drawn leaves less beside the button, and
                // on the larger screens too little for the picture.
                builder: (context, box) => !compact && box.maxWidth < 260
                    ? const SizedBox()
                    : Align(
                        alignment: Alignment.bottomRight,
                        child: DrumKitPicture(
                          width: compact
                              ? (box.maxWidth - 132).clamp(0, 146)
                              : 200,
                        ),
                      ),
              ),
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
                      if (side case final HomeKit side)
                        StatusDot(
                          color: _kitColor(context, side),
                          size: 9,
                          ringed: false,
                        ),
                      Flexible(
                        child: _FittingText(
                          label,
                          lines: 2,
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
                    lines: 2,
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
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minWidth: compact ? 108 : 140,
                        ),
                        child: button,
                      ),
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

Color _kitColor(BuildContext context, HomeKit kit) =>
    kit.connected ? context.tokens.success : context.tokens.mutedText;

class _WeekCard extends StatelessWidget {
  const _WeekCard({required this.playedDays, required this.player});

  final Set<int> playedDays;
  final HomePlayer player;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final names = DateFormat('', l10n.localeName).dateSymbols;
    String initial(int day) => names.STANDALONENARROWWEEKDAYS[day % 7];
    return Card(
      clipBehavior: Clip.antiAlias,
      child: _OpensStreak(
        player: player,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutBuilder(
                builder: (context, box) => Row(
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
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: box.maxWidth),
                      child: _FittingText(
                        playedDays.isEmpty
                            ? l10n.homeWeekNone
                            : l10n.homeWeekDays(playedDays.length),
                        style: context.type.text(
                          TextSize.s14,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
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
      ),
    );
  }
}

/// The whole week card is the button of the streak. A guest has none.
class _OpensStreak extends StatelessWidget {
  const _OpensStreak({required this.player, required this.child});

  final HomePlayer player;
  final Widget child;

  @override
  Widget build(BuildContext context) => switch (player) {
    HomeGuest() => child,
    HomeMember(:final streak, :final onStreak) => MergeSemantics(
      child: Semantics(
        button: true,
        label: AppLocalizations.of(context).streakChipTooltip(streak ?? 0),
        child: InkWell(
          key: const Key('home-week'),
          onTap: onStreak,
          child: child,
        ),
      ),
    ),
  };
}
