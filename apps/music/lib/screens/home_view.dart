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

import '../components/colour_mark.dart';
import '../components/buttons.dart';
import '../components/cards.dart';
import '../components/chips.dart';
import '../components/discord_invitation.dart';
import '../components/drum_kit_picture.dart';
import '../components/ghost_block.dart';
import '../components/header_icon.dart';
import '../components/piece_card.dart';
import '../components/piece_title.dart';
import '../components/player_controls.dart';
import '../components/progress_marks.dart';
import '../components/round_button.dart';
import '../components/score_bar.dart';
import '../components/see_all_link.dart';
import '../components/opening_staff.dart';
import '../components/state_panels.dart';
import '../components/streak_flame.dart';
import '../components/text_height.dart';
import '../components/waiting_pill.dart';
import '../l10n/gen/app_localizations.dart';
import '../state/practice_places.dart' show PracticeSteps, placesPerInstrument;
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
    this.part,
    this.standing,
    this.onSwap,
    super.notes,
  });

  final String composer;

  /// What was played well enough without freeing the place, null when nothing
  /// was.
  final HomePart? part;

  /// Null for a piece in progress.
  final HomeStanding? standing;

  /// Sets it aside for another. Null for a piece that holds no place.
  final VoidCallback? onSwap;

  /// Best score on the whole piece, 0 to 100. Null before the first one.
  final int? score;
}

/// Where a piece that needs no place any more stands.
enum HomeStanding { justFreed, toPolish, mastered }

/// Whose colour marks a part.
enum HomePartMark { rightHand, leftHand, kit }

/// The best score with one hand, or with part of the kit.
class HomePart {
  const HomePart({required this.name, required this.score, required this.mark});

  final String name;
  final int score;
  final HomePartMark mark;

  bool get _isKit => mark == HomePartMark.kit;

  Color _color(BuildContext context) => mark == HomePartMark.rightHand
      ? context.tokens.rightHand
      : context.tokens.leftHand;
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

/// The first lesson of all, or the path once every lesson is done.
class HomeLesson extends HomeSide {
  const HomeLesson({
    required this.title,
    required this.done,
    required this.total,
    required this.onContinue,
    this.finished = false,
  });

  /// The lesson, or that all of them are done.
  final String title;
  final bool finished;

  /// Lessons done, out of those of the block.
  final int done;
  final int total;

  /// Opens the lesson, or the path once every lesson is done.
  final VoidCallback onContinue;

  String _label(AppLocalizations l10n) =>
      finished ? l10n.navPath : l10n.homeFirstLesson;

  String _action(AppLocalizations l10n) =>
      finished ? l10n.homePathReview : l10n.homeBegin;
}

/// Today's session, by its next activity (change: add-music-daily-session).
///
/// Drawings: `Refonte-accueil-seance-*`.
class HomeSession extends HomeSide {
  const HomeSession({
    required this.title,
    required this.done,
    required this.goal,
    required this.onContinue,
  });

  /// The next activity; null once the goal is reached.
  final String? title;

  /// Activities done, out of those that make the day.
  final int done;
  final int goal;

  /// Opens the activity, or the path once the goal is reached.
  final VoidCallback onContinue;
}

class HomeKit extends HomeSide {
  const HomeKit({required this.connected, required this.onOpen});

  final bool connected;

  /// Opens the setup of the kit, or how to connect it when it is not.
  final VoidCallback onOpen;
}

/// The home: up to three pieces in progress, those to replay, and what comes next
/// (change: add-music-practice-places). It only shows what it receives.
///
/// Drawings: `Refonte-places-*`, `Refonte-batterie-accueil-*`,
/// `Refonte-partiel-accueil-*`, `Refonte-etat-accueil-*`.
class HomeView extends StatelessWidget {
  const HomeView({
    super.key,
    required this.places,
    required this.replay,
    required this.steps,
    required this.side,
    required this.playedDays,
    required this.player,
    required this.onChoose,
    required this.onScores,
    this.firstDay = false,
    this.offline = false,
    this.noneHere = false,
    this.reminder,
  });

  /// The pieces in progress, latest first, three at most.
  final List<HomePiece> places;

  /// Three pieces under them: those to replay, then included ones.
  final List<HomeTile> replay;
  final PracticeSteps steps;

  /// Null when there is no lesson to offer: its place goes to what is beside.
  final HomeSide? side;

  /// Days played this week, from 1 for Monday to 7.
  final Set<int> playedDays;
  final HomePlayer player;

  /// Opens the catalogue.
  final VoidCallback onChoose;

  /// Opens the scores of every piece played.
  final VoidCallback onScores;

  /// Whether nothing was ever played on this instrument.
  final bool firstDay;

  /// Says so in the header, in place of the places and of the community.
  final bool offline;

  /// Whether every piece shown needs the network: [replay] then holds what can be
  /// played without it.
  final bool noneHere;

  /// Over the title and what is said beside it, while there is something to say.
  final Widget? reminder;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final latest = places.firstOrNull;
    final invitation = EmptyState(
      title: firstDay ? l10n.homeFirstPiece : l10n.homeNextPiece,
      text: l10n.homePlayUntil(steps.free),
      small: true,
      actions: [
        FilledButton.icon(
          onPressed: onChoose,
          icon: const Icon(Icons.search),
          label: Text(l10n.homeChoose),
        ),
      ],
    );
    final top = latest == null
        ? invitation
        : _LatestCard(piece: latest, steps: steps);
    // What it needs to show everything, in a column of this width.
    double topHeight(double width) => latest == null
        ? invitation.heightFor(context, width, action: l10n.homeChoose)
        : _LatestCard.heightFor(context, latest, steps, width);
    final others = _others(l10n);
    return _HomeFrame(
      title: firstDay ? l10n.homeThreePlaces : l10n.homeMyThree,
      note: _note(l10n),
      reminder: reminder,
      offline: switch ((offline, firstDay, compact)) {
        (false, _, _) => null,
        (_, true, true) => l10n.homeOfflinePlayShort,
        (_, true, false) => l10n.homeOfflinePlay,
        (_, false, true) => l10n.homeOfflineKeptShort,
        (_, false, false) => l10n.homeOfflineKept,
      },
      player: player,
      topHeight: (width, side) =>
          topHeight(_TwoColumns.mainWidth(context, width, side)),
      column: (width) => [
        (_columnTopHeight(topHeight(width)), top),
        (190 + 40 * _extraText(context), _Beside(others)),
        (
          _columnTilesHeight(
            context,
            long: replay.any(
              (tile) => PieceTitle.isLong(
                context,
                tile.title,
                TitleSize.s17,
                (width - 2 * 16) / 3 - 62,
                scaler: TextScaler.noScaling,
              ),
            ),
          ),
          _row(l10n, compact, _columnPaper),
        ),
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
        main: top,
        aside: _Pair(gap: compact ? Gaps.md : Gaps.xl, children: others),
      ),
      bottom: (side, paper, sideHeight) => _TwoColumns(
        side: side,
        main: _row(l10n, compact, paper),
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

  _HeaderNote _note(AppLocalizations l10n) {
    if (firstDay) {
      return _HeaderNote(l10n.homeThreeAtOnce, l10n.homeThreeAtOnceShort);
    }
    final free = placesPerInstrument - places.length;
    return free > 0
        ? _HeaderNote.good(l10n.homePlacesFree(free))
        : _HeaderNote(
            l10n.homePlacesTaken(places.length, steps.free),
            l10n.homePlacesTakenShort(places.length),
          );
  }

  /// The two places beside the big one. The first free one invites to fill it,
  /// unless the big one does.
  List<Widget> _others(AppLocalizations l10n) {
    final others = [
      if (places.isNotEmpty && places.length < placesPerInstrument)
        WaitingSlot(
          title: l10n.homePlaceWaits,
          action: l10n.homeChoose,
          onPressed: onChoose,
        ),
      for (final piece in places.skip(1))
        _OtherCard(piece: piece, steps: steps),
    ];
    return [
      ...others,
      for (var i = others.length; i < placesPerInstrument - 1; i++)
        EmptySlot(label: l10n.homePlaceFree),
    ];
  }

  Widget _row(AppLocalizations l10n, bool compact, double paper) {
    final replays = replay.any((tile) => tile is HomePiece);
    return _PieceRow(
      title: noneHere
          ? l10n.homePlayableNow
          : firstDay
          ? l10n.homeStart
          : replays
          ? l10n.homeReplay
          : l10n.homeAlso,
      link: firstDay
          ? null
          : SeeAllLink(
              key: const Key('home-scores'),
              label: l10n.myScores,
              onPressed: onScores,
            ),
      tiles: [
        for (final piece in replay)
          _PieceTile(
            piece: piece,
            steps: steps,
            paper: paper,
            // Only its level holds on a phone, and where the title of the row
            // says the rest.
            discover: !compact && !firstDay && !noneHere,
          ),
      ],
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
        title: l10n.homeMyThree,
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
double _columnTilesHeight(BuildContext context, {bool long = false}) =>
    50 +
    _columnPaper +
    _tileFoot(context, long: long) +
    20 * _extraText(context);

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
    this.note,
    this.reminder,
    required this.offline,
    required this.player,
    this.community = true,
    this.topHeight,
    required this.column,
    required this.top,
    required this.bottom,
  });

  final String title;

  /// Beside the title, when online.
  final _HeaderNote? note;

  /// Over both, when there is one.
  final Widget? reminder;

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
    child: _reminded(
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Gaps.lg,
        children: [
          if (offline == null && note == null)
            Expanded(child: _Heading(title, TitleSize.s32))
          else ...[
            _Heading(title, TitleSize.s32),
            Expanded(
              child: offline == null
                  ? Padding(
                      padding: const EdgeInsets.only(top: 11),
                      child: note,
                    )
                  : _OfflineChip(offline!, Alignment.topRight),
            ),
          ],
        ],
      ),
      alignment: AlignmentDirectional.topEnd,
      top: -6,
    ),
  );

  /// [line] under the reminder, [top] below its own top.
  Widget _reminded(
    Widget line, {
    required AlignmentDirectional alignment,
    required double top,
  }) => switch (reminder) {
    null => line,
    final reminder => Stack(
      clipBehavior: Clip.none,
      fit: StackFit.expand,
      children: [
        line,
        PositionedDirectional(
          start: 0,
          end: 0,
          top: top,
          child: Align(
            alignment: alignment,
            // Nothing of the line shows around its round ends. Without a
            // reminder, this has no height.
            child: Builder(
              builder: (context) => ColoredBox(
                color: context.tokens.background,
                child: Padding(
                  padding: EdgeInsetsDirectional.only(
                    end: context.metrics.compact ? Gaps.sm : 0,
                  ),
                  child: reminder,
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  };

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
        428 + 240 * _extraText(context),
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
            // Of a fixed height, and full: its texts grow as little as those of
            // the rail.
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.15,
              child: _reminded(
                Row(
                  spacing: 11,
                  children: [
                    _Heading(title, TitleSize.s20),
                    Expanded(
                      child: switch (offline) {
                        final text? => _OfflineChip(text),
                        null => note ?? const SizedBox.shrink(),
                      },
                    ),
                    if (_invites) const DiscordInvitation.homeHeader(),
                    ..._playerActions(context, player),
                  ],
                ),
                alignment: AlignmentDirectional.topStart,
                top: 0,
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

/// How many places are free, beside the title. A shorter sentence when the whole
/// one does not hold there, and none when neither does: the cards say it too.
class _HeaderNote extends StatelessWidget {
  const _HeaderNote(this.text, this.short) : good = false;
  const _HeaderNote.good(this.text) : short = null, good = true;

  final String text;
  final String? short;
  final bool good;

  @override
  Widget build(BuildContext context) {
    final size = context.metrics.compact ? TextSize.s13 : TextSize.s16;
    final style = context.type.text(
      size,
      weight: FontWeight.w600,
      color: good ? context.tokens.success : context.tokens.mutedText,
    );
    return LayoutBuilder(
      builder: (context, box) {
        final shown = [text, ?short]
            .where(
              (words) =>
                  textLineSize(context, words, style).width <= box.maxWidth,
            )
            .firstOrNull;
        return Semantics(
          label: text,
          excludeSemantics: true,
          child: shown == null
              ? const SizedBox.shrink()
              : Text(
                  shown,
                  maxLines: 1,
                  textAlign: TextAlign.end,
                  style: style,
                ),
        );
      },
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
    this.longSize,
  });

  final String text;
  final TitleSize size;
  final FontWeight weight;

  /// See [_FittingText.lines].
  final int lines;

  /// The size of the title of a piece that takes two lines.
  final TitleSize? longSize;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: _FittingText(
      text,
      style: context.type.title(size, weight: weight),
      lines: lines,
      long: switch (longSize) {
        final size? => PieceTitle.longStyle(context, size, weight: weight),
        null => null,
      },
    ),
  );
}

/// One line of text, as large as the player asked for while it fits, and never
/// under the drawn size. It is cut beyond the line, or beyond the second one when
/// it has a style for them.
class _FittingText extends StatelessWidget {
  const _FittingText(
    this.text, {
    required this.style,
    this.lines = 1,
    this.long,
  });

  final String text;
  final TextStyle style;

  /// How many it may take on a phone, at the drawn size, when the player asked
  /// for larger texts.
  final int lines;

  /// On two lines, when the drawn size does not hold on one.
  final TextStyle? long;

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
      if (width(asked) <= box.maxWidth) return shown(asked);
      final drawn = width(TextScaler.noScaling);
      if (long case final long? when drawn > box.maxWidth) {
        return Text(
          unbroken(text),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textScaler: TextScaler.noScaling,
          style: long,
        );
      }
      if (!isTextEnlarged(context)) return shown(asked);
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
  const _LatestCard({required this.piece, required this.steps});

  final HomePiece piece;
  final PracticeSteps steps;

  static EdgeInsets _padding(BuildContext context) => context.metrics.compact
      ? const EdgeInsets.fromLTRB(16, 8, 14, 14)
      : const EdgeInsets.fromLTRB(28, 13.5, 24, 32);

  /// The height it needs on the larger screens, in a column of [width], for its
  /// staff to stay readable. A phone is always high enough.
  static double heightFor(
    BuildContext context,
    HomePiece piece,
    PracticeSteps steps,
    double width,
  ) {
    if (context.metrics.compact) return 0;
    const staff = 100.0;
    final padding = _padding(context);
    final inside = width - padding.horizontal;
    return padding.vertical +
        _LatestHeading.heightFor(context, piece, steps, inside) +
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
        _LatestHeading(piece, steps),
        Expanded(child: _Staff(piece.notes, big: true)),
        _LatestFoot(piece, steps),
      ],
    ),
  );
}

/// The title with its composer beside it, and what was played of it in part at the
/// end. Each goes under the title when one line does not hold them; a title too
/// long for one line takes two.
class _LatestHeading extends StatelessWidget {
  const _LatestHeading(this.piece, this.steps);

  final HomePiece piece;
  final PracticeSteps steps;

  static const _gap = 24.0;

  static TextStyle _title(BuildContext context) =>
      context.type.title(TitleSize.s32, weight: FontWeight.w800);

  static TextStyle _composer(BuildContext context) =>
      context.type.muted(TextSize.s16, weight: FontWeight.w500);

  /// What the title takes, on one line or on two.
  static double _titleHeight(
    BuildContext context,
    HomePiece piece,
    double width,
  ) =>
      PieceTitle.isLong(
        context,
        piece.title,
        TitleSize.s32,
        width,
        scaler: TextScaler.noScaling,
      )
      ? 2 *
            textLineSize(
              context,
              piece.title,
              PieceTitle.longStyle(context, TitleSize.s30),
              scaler: TextScaler.noScaling,
            ).height
      : textLineSize(context, piece.title, _title(context)).height;

  static bool _onOneLine(BuildContext context, HomePiece piece, double width) =>
      textLineSize(context, piece.title, _title(context)).width +
          _gap +
          textLineSize(context, piece.composer, _composer(context)).width <=
      width;

  /// What the part leaves to the title, null when it goes under it.
  static double? _besidePart(
    BuildContext context,
    HomePiece piece,
    PracticeSteps steps,
    double width,
  ) {
    final part = piece.part;
    if (part == null) return width;
    final left = width - _gap - _PartNote.sizeOf(context, part, steps).width;
    return _onOneLine(context, piece, left) ? left : null;
  }

  static double heightFor(
    BuildContext context,
    HomePiece piece,
    PracticeSteps steps,
    double width,
  ) {
    final title = _titleHeight(context, piece, width);
    final part = switch (piece.part) {
      final part? => _PartNote.sizeOf(context, part, steps).height,
      null => 0.0,
    };
    if (_besidePart(context, piece, steps, width) != null &&
        _onOneLine(context, piece, width)) {
      return math.max(title, part);
    }
    return part +
        (_onOneLine(context, piece, width)
            ? title
            : title +
                  textLineSize(
                    context,
                    piece.composer,
                    _composer(context),
                  ).height);
  }

  @override
  Widget build(BuildContext context) {
    final part = switch (piece.part) {
      final part? => _PartNote(part, steps),
      null => null,
    };
    if (context.metrics.compact) {
      const size = TitleSize.s20;
      final title = _Heading(piece.title, size, longSize: size);
      if (part != null) {
        // In place of the composer.
        return LayoutBuilder(
          builder: (context, box) => Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 14,
            children: [
              Expanded(child: title),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: box.maxWidth * .6),
                child: part,
              ),
            ],
          ),
        );
      }
      final style = context.type.muted(TextSize.s13, weight: FontWeight.w500);
      final composer = _FittingText(piece.composer, lines: 2, style: style);
      double drawn(String text, TextStyle style) => textLineSize(
        context,
        text,
        style,
        scaler: TextScaler.noScaling,
      ).width;
      final widths = [
        drawn(piece.title, context.type.title(size)),
        drawn(piece.composer, style),
      ];
      return LayoutBuilder(
        builder: (context, box) =>
            widths.first + widths.last + 14 <= box.maxWidth
            ? _row(14, [
                // Each has at least the room it needs at the drawn size.
                Flexible(flex: widths.first.ceil(), child: title),
                Flexible(flex: widths.last.ceil(), child: composer),
              ])
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [title, composer],
              ),
      );
    }
    final texts = [
      _Heading(piece.title, TitleSize.s32, longSize: TitleSize.s30),
      _FittingText(piece.composer, style: _composer(context)),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        final heading = _onOneLine(context, piece, box.maxWidth)
            ? _row(_gap, texts)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: texts,
              );
        if (part == null) return heading;
        return _besidePart(context, piece, steps, box.maxWidth) != null
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: heading),
                  part,
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [heading, part],
              );
      },
    );
  }

  Widget _row(double gap, List<Widget> texts) => Row(
    crossAxisAlignment: CrossAxisAlignment.baseline,
    textBaseline: TextBaseline.alphabetic,
    spacing: gap,
    children: texts,
  );
}

/// The hand or the part of the kit that is done, and why it does not free the
/// place.
class _PartNote extends StatelessWidget {
  const _PartNote(this.part, this.steps);

  final HomePart part;
  final PracticeSteps steps;

  static double _mark(BuildContext context) => context.metrics.compact ? 8 : 10;
  static double _gap(BuildContext context) => context.metrics.compact ? 6 : 8;

  static String _score(AppLocalizations l10n, HomePart part) =>
      l10n.homePartScore(part.name, part.score);

  static String _why(
    AppLocalizations l10n,
    HomePart part,
    PracticeSteps steps,
  ) => part._isKit
      ? l10n.homeWholeKit(steps.free)
      : l10n.homeWholeHands(steps.free);

  static TextStyle _scoreStyle(BuildContext context) => context.type.text(
    context.metrics.compact ? TextSize.s13 : TextSize.s17,
    weight: FontWeight.w700,
  );

  static TextStyle _whyStyle(BuildContext context) => context.type.muted(
    context.metrics.compact ? TextSize.s12 : TextSize.s15,
    weight: FontWeight.w500,
  );

  static Size sizeOf(BuildContext context, HomePart part, PracticeSteps steps) {
    final l10n = AppLocalizations.of(context);
    final score = textLineSize(
      context,
      _score(l10n, part),
      _scoreStyle(context),
    );
    final why = textLineSize(
      context,
      _why(l10n, part, steps),
      _whyStyle(context),
    );
    return Size(
      math
          .max(_mark(context) + _gap(context) + score.width, why.width)
          .ceilToDouble(),
      score.height + why.height,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: _gap(context),
          children: [
            ColourMark(color: part._color(context), size: _mark(context)),
            Flexible(
              child: _FittingText(
                _score(l10n, part),
                style: _scoreStyle(context),
              ),
            ),
          ],
        ),
        _FittingText(_why(l10n, part, steps), style: _whyStyle(context)),
      ],
    );
  }
}

/// The score, the button that swaps the piece and the one that resumes it. On the
/// larger screens the buttons go under the score when one line does not hold them.
class _LatestFoot extends StatelessWidget {
  const _LatestFoot(this.piece, this.steps);

  final HomePiece piece;
  final PracticeSteps steps;

  static const _scoreWidth = 88.0;

  /// A shorter bar no longer reads as one.
  static const _shortestBar = 64.0;
  static const _between = Gaps.md;
  static const _swapSize = 52.0;

  /// Under this width the button of a phone has no room for its icon.
  static const _iconFrom = 130.0;

  static String _action(AppLocalizations l10n, HomePiece piece) =>
      switch (piece.part) {
        null => l10n.homeResume,
        final part when part._isKit => l10n.homeAllKit,
        _ => l10n.homeBothHands,
      };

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
                _action(l10n, piece),
                context.type.text(
                  ButtonSize.medium.of(context.metrics).$2,
                  weight: FontWeight.w700,
                ),
              );
    final swap = piece.onSwap == null ? 0 : _swapSize + 8;
    return score + Gaps.lg + swap + action <= width;
  }

  static double heightFor(BuildContext context, HomePiece piece, double width) {
    final button = math.max(
      ButtonSize.medium.of(context.metrics).$1,
      heightForText(context, 40),
    );
    if (_onOneLine(context, piece, width)) return button;
    final score = textLineSize(
      context,
      '0',
      context.type.title(TitleSize.s32, weight: FontWeight.w800),
    ).height;
    return math.max(score, piece.onSwap == null ? 0 : _swapSize) +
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
          Expanded(child: _NamedSteps(score, steps, height: compact ? 10 : 14)),
        ],
      ),
      null => _NoScore(compact ? TextSize.s15 : TextSize.s20),
    };
    Widget action({bool icon = true}) => piece.onPlay == null
        ? _WhenBackOnline(icon: icon)
        : ButtonScale(
            size: ButtonSize.medium,
            child: FilledButton.icon(
              key: const Key('home-latest'),
              onPressed: piece.onPlay,
              icon: icon ? const Icon(Icons.play_arrow) : null,
              // Smaller rather than cut in the middle of a word.
              label: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(_action(AppLocalizations.of(context), piece)),
              ),
            ),
          );
    final swap = piece.onSwap == null
        ? null
        : _SwapButton(piece, size: compact ? 44 : _swapSize);
    Widget line(Widget action) => Row(
      children: [
        Expanded(child: score),
        SizedBox(width: compact ? 4 : (swap == null ? Gaps.lg : 10)),
        if (swap != null) ...[swap, SizedBox(width: compact ? 4 : 8)],
        action,
      ],
    );
    if (compact) {
      return LayoutBuilder(
        builder: (context, box) {
          // Leaves the score its place.
          final width = box.maxWidth * .56 - (swap == null ? 0 : 48);
          return line(
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: width),
              // Longer words, or a smaller phone, take the room of the icon.
              child: action(
                icon:
                    (piece.part == null || piece.onPlay == null) &&
                    width >= _iconFrom,
              ),
            ),
          );
        },
      );
    }
    return LayoutBuilder(
      builder: (context, box) => _onOneLine(context, piece, box.maxWidth)
          ? line(action())
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: _between,
              children: [
                Row(
                  spacing: 10,
                  children: [
                    Expanded(
                      child: piece.score == null
                          ? const _NoScore.besideSwap()
                          : score,
                    ),
                    ?swap,
                  ],
                ),
                action(),
              ],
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

/// The score with a notch at both steps.
class _Bar extends StatelessWidget {
  const _Bar(this.score, this.steps, {this.height});

  final int score;
  final PracticeSteps steps;
  final double? height;

  @override
  Widget build(BuildContext context) => ScoreBar(
    value: score / 100,
    height: height,
    steps: [steps.free / 100, steps.mastered / 100],
    masteredAt: steps.mastered / 100,
    semanticLabel: AppLocalizations.of(
      context,
    ).homeScoreSteps(score, steps.free, steps.mastered),
  );
}

/// The bar of the big card, with each step named under its notch: in words, or by
/// its score where there is less room.
class _NamedSteps extends StatelessWidget {
  const _NamedSteps(this.score, this.steps, {required this.height});

  final int score;
  final PracticeSteps steps;
  final double height;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final style = context.type.muted(
      compact ? TextSize.s13 : TextSize.s12,
      weight: FontWeight.w600,
    );
    Size sizeOf(String name) =>
        textLineSize(context, name, style, scaler: TextScaler.noScaling);
    final line = sizeOf('0').height;
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        final at = [width * steps.free / 100, width * steps.mastered / 100];
        bool holds(List<String> names) =>
            at[0] + sizeOf(names[0]).width / 2 + 6 <=
            at[1] - sizeOf(names[1]).width / 2;
        final names = [
          if (!compact) [l10n.homePlaceFree, l10n.summaryMastered],
          [l10n.homeScore(steps.free), l10n.homeScore(steps.mastered)],
        ].where(holds).firstOrNull;
        // As much above as under, so that the bar stays level with the score.
        return SizedBox(
          height: height + 2 * line,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              _Bar(score, steps, height: height),
              if (names != null)
                for (final (i, name) in names.indexed)
                  Positioned(
                    left: at[i] - sizeOf(name).width / 2,
                    bottom: 0,
                    child: ExcludeSemantics(
                      child: Text(
                        name,
                        textScaler: TextScaler.noScaling,
                        style: style,
                      ),
                    ),
                  ),
            ],
          ),
        );
      },
    );
  }
}

class _SwapButton extends StatelessWidget {
  const _SwapButton(this.piece, {required this.size});

  final HomePiece piece;
  final double size;

  @override
  Widget build(BuildContext context) => RoundButton(
    icon: Icons.swap_horiz,
    label: AppLocalizations.of(context).homeSwapPiece(piece.title),
    onPressed: piece.onSwap!,
    size: size,
  );
}

/// In place of the percentage and its bar.
class _NoScore extends StatelessWidget {
  const _NoScore(this.size) : _wraps = false;

  /// On two lines, where the button that swaps leaves it less room.
  const _NoScore.besideSwap() : size = TextSize.s15, _wraps = true;

  final TextSize size;
  final bool _wraps;

  static TextStyle styleOf(BuildContext context, TextSize size) =>
      context.type.muted(size, weight: FontWeight.w600);

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context).homeNoScore;
    final style = styleOf(context, size);
    return _wraps
        ? Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textScaler: TextScaler.noScaling,
            style: style,
          )
        : _FittingText(text, lines: 2, style: style);
  }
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
  const _OtherCard({required this.piece, required this.steps});

  final HomePiece piece;
  final PracticeSteps steps;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final paper = PaperSurface(
      radius: compact ? 10 : 16,
      child: _Staff(piece.notes),
    );
    return Card(
      child: compact
          ? LayoutBuilder(
              builder: (context, box) => Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(Gaps.sm).copyWith(right: 0),
                    child: SizedBox(
                      // As drawn. A narrower or a higher card leaves the width
                      // to its texts and its button.
                      width: math.min(
                        (box.maxHeight - 2 * Gaps.sm) * 104 / 96,
                        (box.maxWidth - 2 * Gaps.sm) * .4,
                      ),
                      child: paper,
                    ),
                  ),
                  Expanded(child: _phoneSide(context, box.maxHeight)),
                ],
              ),
            )
          : Padding(
              padding: const EdgeInsets.all(Gaps.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: paper),
                  _largeFoot(context),
                ],
              ),
            ),
    );
  }

  Widget _largeFoot(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SizedBox(
      height:
          96 +
          40 * _extraText(context) +
          (_isLong(context, TitleSize.s19, box.maxWidth - 20) ? 18 : 0),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 8, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Heading(
              piece.title,
              TitleSize.s20,
              weight: FontWeight.w700,
              longSize: TitleSize.s19,
            ),
            const SizedBox(height: Gaps.xs),
            Row(
              children: [
                if (piece.score case final score?) ...[
                  SizedBox(
                    width: 52,
                    child: _Score(
                      score,
                      TitleSize.s18,
                      weight: FontWeight.w700,
                    ),
                  ),
                  Expanded(child: _Bar(score, steps)),
                ] else
                  const Expanded(child: _NoScore(TextSize.s15)),
                const SizedBox(width: Gaps.md),
                if (piece.onSwap != null) ...[
                  _SwapButton(piece, size: 48),
                  const SizedBox(width: Gaps.xs),
                ],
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
    ),
  );

  bool _isLong(BuildContext context, TitleSize size, double width) =>
      PieceTitle.isLong(
        context,
        piece.title,
        size,
        width,
        scaler: TextScaler.noScaling,
      );

  /// Under this width, the button that plays has no room for its word.
  static const _wordsFrom = 130.0;

  /// The lowest card that holds a title on two lines, its score and its button.
  static const _twoLinesFrom = 106.0;

  Widget _phoneSide(BuildContext context, double height) => LayoutBuilder(
    builder: (context, box) {
      final long =
          height >= _twoLinesFrom &&
          _isLong(context, TitleSize.s15, box.maxWidth - 24);
      // Two lines take the margins of a low card.
      final left = long ? (height - _twoLinesFrom).clamp(0.0, 4.0) : 0.0;
      return Padding(
        padding: EdgeInsets.fromLTRB(
          Gaps.sm,
          long ? 3 + left / 4 : 13,
          Gaps.md,
          long ? 5 + left * 3 / 4 : 8,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: Gaps.xs),
              child: _Heading(
                piece.title,
                TitleSize.s15,
                weight: FontWeight.w700,
                lines: 2,
                longSize: long ? TitleSize.s15 : null,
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
                    Expanded(child: _Bar(score, steps)),
                  ] else
                    const Expanded(child: _NoScore(TextSize.s13)),
                ],
              ),
            ),
            const Spacer(),
            LayoutBuilder(
              builder: (context, box) => Row(
                spacing: 8,
                children: [
                  if (piece.onSwap != null) _SwapButton(piece, size: 44),
                  if (piece.onPlay == null)
                    const _NeedsNetwork()
                  else if (piece.onSwap != null && box.maxWidth < _wordsFrom)
                    RoundButton(
                      size: CymbraMetrics.touch,
                      icon: Icons.play_arrow,
                      label: AppLocalizations.of(
                        context,
                      ).homeResumePiece(piece.title),
                      onPressed: piece.onPlay!,
                    )
                  else
                    Expanded(
                      child: ButtonScale(
                        size: ButtonSize.small,
                        side: Gaps.sm,
                        child: ElevatedButton.icon(
                          onPressed: piece.onPlay,
                          icon: const Icon(Icons.play_arrow),
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(AppLocalizations.of(context).navPlay),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _PieceRow extends StatelessWidget {
  const _PieceRow({required this.title, required this.tiles, this.link});

  final String title;
  final List<Widget> tiles;

  /// Leads to more of them.
  final Widget? link;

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
              ?link,
            ],
          ),
        ),
        if (!compact) const SizedBox(height: 6),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: compact ? 10 : 16,
            children: [for (final tile in tiles) Expanded(child: tile)],
          ),
        ),
      ],
    );
  }
}

/// Under the paper of a [_PieceTile]. On a phone, larger texts may take several
/// lines there, at the drawn size. Higher under a [long] title.
double _tileFoot(BuildContext context, {bool long = false}) {
  final extra = 40 * _extraText(context);
  if (!context.metrics.compact) return (long ? 74 : 58) + extra;
  final drawn = long ? 54.0 : 42.0;
  return isTextEnlarged(context) ? math.max(110, drawn + extra) : drawn;
}

/// A piece on its paper, with its name and a line below.
class _PieceTile extends StatelessWidget {
  const _PieceTile({
    required this.piece,
    required this.steps,
    required this.paper,
    required this.discover,
  });

  final HomeTile piece;
  final PracticeSteps steps;

  /// Height of the paper.
  final double paper;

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
    final size = compact ? TitleSize.s13 : TitleSize.s17;
    // The button ends above the line under the title.
    final beside = compact || onPlay == null ? 0.0 : 62.0;
    // The button overflows the paper by 22 on the larger screens.
    return GestureDetector(
      onTap: onPlay,
      excludeFromSemantics: true,
      behavior: HitTestBehavior.opaque,
      child: LayoutBuilder(
        builder: (context, box) => SizedBox(
          height:
              paper +
              _tileFoot(
                context,
                long: PieceTitle.isLong(
                  context,
                  piece.title,
                  size,
                  box.maxWidth - beside,
                  scaler: TextScaler.noScaling,
                ),
              ),
          child: Stack(
            children: [
              Positioned.fill(
                bottom: null,
                child: SizedBox(
                  height: paper,
                  child: PaperSurface(
                    radius: compact ? 10 : 16,
                    child: Row(
                      children: [
                        Expanded(child: _Staff(piece.notes)),
                        if (compact && onPlay != null)
                          Builder(
                            builder: (context) => DiscButton(
                              icon: Icons.play_arrow,
                              label: label,
                              onPressed: onPlay,
                              size: 30,
                              behind: context.tokens.paper,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: paper + (compact ? 3 : 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(right: beside),
                      child: _Heading(
                        piece.title,
                        size,
                        weight: FontWeight.w700,
                        longSize: size,
                      ),
                    ),
                    switch (piece) {
                      HomePiece() => _ReplayScore(piece: piece, steps: steps),
                      HomeSuggestion(:final level) => _FittingText(
                        discover ? '${l10n.homeDiscover} · $level' : level,
                        lines: 2,
                        style: context.type.muted(
                          compact ? TextSize.s12 : TextSize.s14,
                          weight: FontWeight.w600,
                        ),
                      ),
                    },
                  ],
                ),
              ),
              if (!compact && onPlay != null)
                Positioned(
                  right: 2,
                  top: paper - 30,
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
      ),
    );
  }
}

/// The best score of a piece to replay, and where it stands or whether it needs
/// the network.
class _ReplayScore extends StatelessWidget {
  const _ReplayScore({required this.piece, required this.steps});

  final HomePiece piece;
  final PracticeSteps steps;

  String _text(AppLocalizations l10n, {bool short = false}) {
    final score = piece.score;
    if (score == null) return l10n.homeNoScore;
    final left = steps.mastered - score;
    return switch (piece.standing) {
      HomeStanding.mastered => l10n.homeScoreMastered(score),
      HomeStanding.justFreed when short => l10n.homeScoreFreedShort(score),
      HomeStanding.justFreed => l10n.homeScoreFreed(score),
      HomeStanding.toPolish when left > 0 => l10n.homeScoreToGo(score, left),
      _ => l10n.homeScore(score),
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final absent = piece.onPlay == null;
    final mastered = !absent && piece.standing == HomeStanding.mastered;
    final score = piece.score;
    final shown = score == null ? l10n.homeNoScore : l10n.homeScore(score);
    final style = context.type.text(
      compact ? TextSize.s12 : TextSize.s14,
      weight: FontWeight.w600,
      color: mastered ? tokens.success : tokens.mutedText,
    );
    String text(double width) {
      if (absent) return '$shown · ${l10n.homeNeedsNetwork}';
      final whole = _text(l10n);
      return !compact && textLineSize(context, whole, style).width <= width
          ? whole
          : _text(l10n, short: true);
    }

    final icon = absent
        ? (Icons.wifi_off, tokens.leftHand)
        : mastered
        ? (Icons.check_circle, tokens.success)
        : null;
    final size = compact ? 15.0 : 18.0;
    return LayoutBuilder(
      builder: (context, box) {
        final beside = box.maxWidth - (icon == null ? 0 : size + 5);
        // The longest words of a language take the room of the icon on the
        // smallest phones.
        final holds = text(beside)
            .split(' ')
            .every(
              (word) =>
                  textLineSize(
                    context,
                    word,
                    style,
                    scaler: TextScaler.noScaling,
                  ).width <=
                  beside,
            );
        return Row(
          spacing: 5,
          children: [
            if (icon case (final icon, final color) when holds)
              Icon(icon, size: size, color: color),
            Flexible(
              child: _FittingText(
                text(holds ? beside : box.maxWidth),
                lines: 4,
                style: style,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// In place of the button of the big card, for a piece that is not on the
/// device.
class _WhenBackOnline extends StatelessWidget {
  const _WhenBackOnline({this.icon = true});

  /// Its words take the room of the icon on the smallest phones.
  final bool icon;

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
    icon: icon
        ? Icon(Icons.wifi_off, size: _icon(context), color: context.tokens.text)
        : null,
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
    final compact = context.metrics.compact;
    return CircleAvatar(
      radius: compact ? 22 : 24,
      backgroundColor: context.tokens.raised,
      child: Icon(
        Icons.wifi_off,
        size: compact ? 18 : 24,
        color: context.tokens.leftHand,
        semanticLabel: AppLocalizations.of(context).homeWithNetwork,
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
        side._label(l10n),
        side.title,
        side._action(l10n),
        side.onContinue,
      ),
      HomeSession(:final title, :final done, :final goal) => (
        // A phone has no room for the count beside the button.
        compact ? l10n.homeSessionCount(done, goal) : l10n.homeSession,
        title ?? l10n.sessionDone,
        title == null ? l10n.homeSessionPath : l10n.continueLabel,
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
        // On one line in the narrower cards, whose height is that of one.
        child: compact
            ? Text(action)
            : FittedBox(fit: BoxFit.scaleDown, child: Text(action)),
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
                    HomeLesson() || HomeSession() when compact => button,
                    HomeLesson() || HomeSession() => Row(
                      children: [
                        button,
                        const SizedBox(width: Gaps.md),
                        // Smaller where a longer button leaves them little.
                        Expanded(
                          child: SizedBox(
                            height: 44,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 180,
                                ),
                                child: switch (side) {
                                  HomeLesson(:final done, :final total) =>
                                    StepDots(done: done, total: total),
                                  HomeSession(:final done, :final goal) => Text(
                                    l10n.sessionCount(done, goal),
                                    style: context.type.text(
                                      TextSize.s15,
                                      weight: FontWeight.w700,
                                    ),
                                  ),
                                  HomeKit() => null,
                                },
                              ),
                            ),
                          ),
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
