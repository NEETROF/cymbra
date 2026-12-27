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
import '../components/choice_menu.dart';
import '../components/discord_invitation.dart';
import '../components/ranking.dart';
import '../components/segmented_tabs.dart';
import '../components/state_panels.dart';
import '../l10n/gen/app_localizations.dart';
import '../layout/device_class.dart';
import '../state/app_area.dart';
import '../state/community_invite.dart';
import '../state/global_leaderboard.dart';
import '../state/global_leaderboard_notifier.dart';
import '../state/instrument_context.dart';
import '../state/leaderboard.dart';
import '../state/now_provider.dart';
import '../state/session_notifier.dart';
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import '../theme/redesign_theme.dart';
import '../widgets/leaderboard_text.dart';
import '../widgets/player_profile_panel.dart';
import 'onboarding/sign_in_invitation.dart';
import 'open_area.dart';

/// The Community **area** (changes: add-global-leaderboard,
/// split-music-season-leaderboards, add-discord-notifications): the ranking of
/// the season for the instrument in use, and the invitation to the community
/// server.
///
/// The ranking is open to any signed-in player — including a private or
/// under-age one, who is simply not *listed* to others but always sees their own
/// place. A guest is invited to sign in; the invitation to the server needs no
/// account.
class CommunityScreen extends ConsumerStatefulWidget {
  const CommunityScreen({super.key, this.initialMode = LeaderboardMode.tempo});

  final LeaderboardMode initialMode;

  @override
  ConsumerState<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends ConsumerState<CommunityScreen> {
  // Both are kept when the instrument changes.
  late LeaderboardMode _mode = widget.initialMode;

  /// The selected season, or the empty string for the CURRENT one (the family key
  /// the notifier expects).
  String _seasonId = '';

  @override
  Widget build(BuildContext context) => RedesignTheme(
    child: Builder(
      builder: (context) {
        final signedIn = ref.watch(canUseOnlineServicesProvider);
        final compact = context.metrics.compact;
        return Scaffold(
          body: SafeArea(
            bottom: false,
            child: Padding(
              padding: switch ((compact, isDesktopOrWebPlatform)) {
                (true, _) => const EdgeInsets.fromLTRB(16, 14, 8, 14),
                // The title is a little higher than the pills beside it.
                (_, true) => const EdgeInsets.fromLTRB(32, 25, 32, 28),
                _ => const EdgeInsets.fromLTRB(28, 25, 24, 32),
              },
              child: LayoutBuilder(
                builder: (context, constraints) {
                  // Beside the rail of a small desktop window, neither the
                  // pills beside the title nor two columns have room.
                  final narrow = !compact && constraints.maxWidth < 800;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _header(context, signedIn: signedIn, narrow: narrow),
                      SizedBox(height: compact ? 12 : (narrow ? 20 : 28)),
                      Expanded(
                        child: signedIn
                            ? _season(context, narrow: narrow)
                            : _guest(context, narrow: narrow),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    ),
  );

  Widget _header(
    BuildContext context, {
    required bool signedIn,
    required bool narrow,
  }) {
    final text = LeaderboardText.of(context);
    final compact = context.metrics.compact;
    final title = Text(
      text.l10n.communityTitle,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: context.type.title(compact ? TitleSize.s26 : TitleSize.s42),
    );
    final mode = SegmentedTabs(
      key: const Key('community-mode'),
      values: LeaderboardMode.values,
      selected: _mode,
      labelOf: text.mode,
      onSelected: (mode) => setState(() => _mode = mode),
      expand: true,
      height: compact ? 44 : 52,
      textSize: compact ? TextSize.s14 : TextSize.s16,
    );
    if (narrow && signedIn) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          title,
          Row(
            spacing: 12,
            children: [
              Expanded(child: mode),
              _seasonMenu(text),
            ],
          ),
        ],
      );
    }
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: compact ? 44 : 52),
      child: Row(
        children: [
          Expanded(child: title),
          if (signedIn) ...[
            SizedBox(width: compact ? 210 : 270, child: mode),
            SizedBox(width: compact ? 8 : 12),
            _seasonMenu(text),
          ],
        ],
      ),
    );
  }

  /// The season menu: the live season plus every snapshotted past one. While
  /// the season list is loading (or if it fails), the screen simply stays on the
  /// current season rather than blocking the board.
  Widget _seasonMenu(LeaderboardText text) {
    final seasons =
        ref.watch(globalSeasonsProvider).valueOrNull ?? GlobalSeasons.empty;
    final daysLeft = seasonDaysLeft(
      seasons.currentSeasonId,
      ref.watch(nowFnProvider)(),
    );
    final compact = context.metrics.compact;
    return ChoiceMenu<String>(
      key: const Key('community-season'),
      semanticLabel: text.l10n.communitySeasonChoose,
      selected: _seasonId,
      onSelected: (id) => setState(() => _seasonId = id),
      choices: [
        (
          value: '',
          label: text.l10n.communitySeasonCurrent,
          detail: switch (daysLeft) {
            null => null,
            final days when compact => text.l10n.communitySeasonDays(days),
            final days => text.l10n.communitySeasonDaysLeft(days),
          },
        ),
        for (final id in seasons.pastSeasonIds)
          (value: id, label: text.season(id), detail: null),
      ],
    );
  }

  Widget _guest(BuildContext context, {required bool narrow}) {
    final l10n = AppLocalizations.of(context);
    return _WithInvitation(
      narrow: narrow,
      child: EmptyState(
        title: l10n.communityGuestTitle,
        text: l10n.communityGuestText,
        actions: [
          FilledButton.icon(
            key: const Key('community-sign-in'),
            icon: const Icon(Icons.login),
            label: Text(l10n.signIn),
            onPressed: () => Navigator.of(context, rootNavigator: true).push(
              MaterialPageRoute<void>(
                settings: const RouteSettings(name: signInInvitationRouteName),
                builder: (_) => const SignInInvitationScreen(
                  benefit: SignInBenefit.leaderboards,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _season(BuildContext context, {required bool narrow}) {
    final l10n = AppLocalizations.of(context);
    final instrument = ref.watch(effectiveInstrumentContextProvider);
    final provider = globalLeaderboardProvider(_mode, _seasonId, instrument);
    final past = _seasonId.isNotEmpty;
    return ref
        .watch(provider)
        .when(
          loading: () => _WithInvitation(
            narrow: narrow,
            child: const Center(child: CircularProgressIndicator()),
          ),
          error: (_, _) => _WithInvitation(
            narrow: narrow,
            child: Align(
              alignment: Alignment.topCenter,
              child: NoticeBanner(
                icon: Icons.cloud_off,
                title: l10n.leaderboardError,
                text: l10n.communityErrorText,
                action: ButtonScale(
                  size: ButtonSize.medium,
                  child: FilledButton(
                    onPressed: () => ref.invalidate(provider),
                    child: Text(l10n.leaderboardRetry),
                  ),
                ),
              ),
            ),
          ),
          data: (board) => board.entries.isEmpty && board.own == null
              ? _WithInvitation(
                  narrow: narrow,
                  child: past
                      ? EmptyState(
                          title: l10n.communityEmptyPastTitle,
                          text: l10n.communitySeasonOver,
                        )
                      : EmptyState(
                          title: l10n.communityEmptyTitle,
                          text: instrument == AppInstrument.drums
                              ? l10n.communityEmptyTextDrums
                              : l10n.communityEmptyText,
                          actions: [
                            FilledButton.icon(
                              key: const Key('community-choose-piece'),
                              icon: const Icon(Icons.search),
                              label: Text(l10n.communityChoosePiece),
                              onPressed: () => unawaited(
                                goToArea(context, ref, AppArea.catalogue),
                              ),
                            ),
                          ],
                        ),
                )
              : _Standings(board: board, past: past, narrow: narrow),
        );
  }
}

/// The invitation to the community server next to [child], which takes the rest
/// of the page: above it, or below on a phone.
class _WithInvitation extends ConsumerWidget {
  const _WithInvitation({required this.child, this.narrow = false});

  final Widget child;

  /// No room for the words of the band: the short card takes its place.
  final bool narrow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final compact = context.metrics.compact;
    final parts = [
      if (ref.watch(communityInviteEnabledProvider))
        narrow
            ? const DiscordInvitation.communityCard()
            : const DiscordInvitation.community(),
      Expanded(child: child),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: compact ? 12 : 20,
      children: compact ? parts.reversed.toList() : parts,
    );
  }
}

/// The podium and the player's place, beside everybody who follows.
class _Standings extends ConsumerWidget {
  const _Standings({
    required this.board,
    required this.past,
    required this.narrow,
  });

  final GlobalLeaderboard board;
  final bool past;

  /// No room for two columns: everything follows in one, which scrolls.
  final bool narrow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (narrow) {
      return SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 20,
          children: [
            if (ref.watch(communityInviteEnabledProvider))
              const DiscordInvitation.communityCard(),
            SizedBox(height: 320, child: _podium(context, ref)),
            _OwnPlace(board: board, past: past),
            _list(context, ref),
          ],
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) =>
          _columns(context, ref, constraints.maxWidth),
    );
  }

  Widget _columns(BuildContext context, WidgetRef ref, double width) {
    final compact = context.metrics.compact;
    final gap = compact ? 12.0 : 20.0;
    final drawn = isDesktopOrWebPlatform ? 480.0 : 460.0;
    final columns = Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: gap,
      children: [
        SizedBox(
          // Narrower than drawn: both columns shrink.
          width: compact ? 300 : math.min(drawn, width * .48),
          child: LayoutBuilder(
            // Large text or a low window: the column scrolls rather than
            // squeezing the podium away.
            builder: (context, constraints) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: compact ? 170 : 240,
                          ),
                          child: _podium(context, ref),
                        ),
                      ),
                      SizedBox(height: gap),
                      _OwnPlace(board: board, past: past),
                      if (compact &&
                          ref.watch(communityInviteEnabledProvider)) ...[
                        SizedBox(height: gap),
                        const DiscordInvitation.communityCard(),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        Expanded(child: _list(context, ref)),
      ],
    );
    return compact ? columns : _WithInvitation(child: columns);
  }

  bool _isPlayer(WidgetRef ref, GlobalLeaderboardEntry entry) =>
      board.isViewer(entry) || entry.userId == ref.watch(currentUserIdProvider);

  /// Opens a panel over the ranking, which keeps its scroll, mode and season.
  /// Never for the player's own name.
  VoidCallback? _profileOf(
    BuildContext context,
    WidgetRef ref,
    GlobalLeaderboardEntry entry,
  ) => _isPlayer(ref, entry)
      ? null
      : () => showPlayerProfilePanel(context, userId: entry.userId);

  Widget _podium(BuildContext context, WidgetRef ref) {
    final text = LeaderboardText.of(context);
    return Podium(
      semanticLabel: text.l10n.communityTopThree,
      places: [
        for (final entry in board.entries.take(3))
          (
            rank: text.place(entry.rank),
            name: entry.label ?? text.l10n.leaderboardAnonymous,
            value: text.pointsWithUnit(entry.score),
            onTap: _profileOf(context, ref, entry),
            tapHint: text.l10n.leaderboardSeeProfile(
              entry.label ?? text.l10n.leaderboardAnonymous,
            ),
          ),
      ],
    );
  }

  Widget _list(BuildContext context, WidgetRef ref) {
    final text = LeaderboardText.of(context);
    final compact = context.metrics.compact;
    // The podium already shows the first three; with nobody after them the
    // list would be empty, so it then shows them.
    final entries = board.entries.length > 3
        ? board.entries.sublist(3)
        : board.entries;
    return Card(
      child: entries.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(Gaps.xl),
                child: Text(
                  text.l10n.leaderboardEmpty,
                  textAlign: TextAlign.center,
                  style: context.type.muted(TextSize.s15),
                ),
              ),
            )
          : narrow
          ? Column(
              children: [
                for (final entry in entries) _row(context, ref, entry),
              ],
            )
          : ListView.builder(
              padding: EdgeInsets.symmetric(vertical: compact ? 4 : 0),
              itemCount: entries.length,
              itemBuilder: (context, index) =>
                  _row(context, ref, entries[index]),
            ),
    );
  }

  Widget _row(
    BuildContext context,
    WidgetRef ref,
    GlobalLeaderboardEntry entry,
  ) {
    final text = LeaderboardText.of(context);
    final compact = context.metrics.compact;
    final isPlayer = _isPlayer(ref, entry);
    final name = text.name(entry.label, isPlayer: isPlayer);
    return RankRow(
      rank: entry.rank,
      name: name,
      initialOf: entry.label,
      detail: text.l10n.globalLeaderboardPieces(entry.contributingPieces),
      value: compact
          ? text.points(entry.score)
          : text.pointsWithUnit(entry.score),
      minHeight: compact ? 52 : (isDesktopOrWebPlatform ? 69 : 71),
      isPlayer: isPlayer,
      tapHint: text.l10n.leaderboardSeeProfile(name),
      onTap: _profileOf(context, ref, entry),
    );
  }
}

/// The player's own place — always shown once they have played, even when they
/// are private or under-age and therefore not listed to others.
class _OwnPlace extends StatelessWidget {
  const _OwnPlace({required this.board, required this.past});

  final GlobalLeaderboard board;
  final bool past;

  @override
  Widget build(BuildContext context) {
    final text = LeaderboardText.of(context);
    final compact = context.metrics.compact;
    final own = board.own;
    return Card(
      key: const Key('community-own-standing'),
      child: Padding(
        padding: compact
            ? const EdgeInsets.fromLTRB(16, 13, 16, 5)
            : const EdgeInsets.fromLTRB(26, 22, 26, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              past && own != null
                  ? text.l10n.communityFinishedAt
                  : text.l10n.leaderboardYourStanding,
              style: context.type.muted(
                compact ? TextSize.s13 : TextSize.s16,
                weight: FontWeight.w600,
              ),
            ),
            if (own == null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Gaps.sm),
                child: Text(
                  past
                      ? text.l10n.communityNotPlayed
                      : text.l10n.leaderboardNoPlace,
                  style: context.type.title(
                    compact ? TitleSize.s18 : TitleSize.s26,
                  ),
                ),
              )
            else
              Row(
                spacing: Gaps.sm,
                children: [
                  Expanded(
                    child: Text(
                      text.placeOf(own.rank, board.total),
                      style: context.type.title(
                        compact ? TitleSize.s26 : TitleSize.s42,
                      ),
                    ),
                  ),
                  Text(
                    text.pointsWithUnit(own.score),
                    style: context.type.title(
                      compact ? TitleSize.s18 : TitleSize.s26,
                      weight: FontWeight.w700,
                      color: context.tokens.accent,
                    ),
                  ),
                ],
              ),
            // No room for it on a phone: the drawing leaves it out.
            if (!compact) ...[
              const SizedBox(height: 5),
              Text(
                past ? text.l10n.communitySeasonOver : text.l10n.communityRule,
                style: context.type.muted(TextSize.s17, height: 25 / 17),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
