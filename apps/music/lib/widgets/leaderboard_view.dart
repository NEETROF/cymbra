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

import '../components/buttons.dart';
import '../components/message_dialog.dart';
import '../components/ranking.dart';
import '../components/segmented_tabs.dart';
import '../state/leaderboard.dart';
import '../state/leaderboard_notifier.dart';
import '../state/session_notifier.dart';
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import '../theme/redesign_theme.dart';
import 'leaderboard_text.dart';
import 'player_profile_panel.dart';

/// A piece's leaderboards (change: add-play-leaderboards): a tempo/reaction toggle
/// over the ranked public entries, always showing the viewer their own rank +
/// personal best (even when private) and highlighting their own row when present.
///
/// Driven entirely through the injectable [leaderboardProvider], so it renders in
/// a test with a fake board — no native library, no live backend.
class LeaderboardView extends ConsumerStatefulWidget {
  const LeaderboardView({
    super.key,
    required this.scoreId,
    required this.title,
    this.initialMode = LeaderboardMode.tempo,
  });

  final String scoreId;

  /// Empty where the host already names the piece.
  final String title;
  final LeaderboardMode initialMode;

  @override
  ConsumerState<LeaderboardView> createState() => _LeaderboardViewState();
}

class _LeaderboardViewState extends ConsumerState<LeaderboardView> {
  late LeaderboardMode _mode = widget.initialMode;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (widget.title.isNotEmpty) ...[
        Text(
          widget.title,
          textAlign: TextAlign.center,
          style: context.type.muted(TextSize.s13),
        ),
        const SizedBox(height: Gaps.sm),
      ],
      _ModeTabs(mode: _mode, onChanged: _show),
      const SizedBox(height: Gaps.md),
      _OwnLine(scoreId: widget.scoreId, mode: _mode),
      Flexible(
        child: _Ranking(scoreId: widget.scoreId, mode: _mode, shrinkWrap: true),
      ),
    ],
  );

  void _show(LeaderboardMode mode) => setState(() => _mode = mode);
}

/// Open a piece's leaderboards as a modal dialog (change: add-play-leaderboards).
/// Reachable from the score, the profile, and the end-of-session summary.
///
/// [onPlay] plays the piece again once the dialog is closed; without it there is
/// no such button. [opening] is the beginning of the piece on paper, shown on a
/// phone.
Future<void> showLeaderboard(
  BuildContext context, {
  required String scoreId,
  required String title,
  LeaderboardMode initialMode = LeaderboardMode.tempo,
  VoidCallback? onPlay,
  Widget? opening,
}) => showCymbraDialog<void>(
  context,
  builder: (_) => RedesignTheme(
    child: _PieceDialog(
      scoreId: scoreId,
      title: title,
      initialMode: initialMode,
      onPlay: onPlay,
      opening: opening,
    ),
  ),
);

class _PieceDialog extends ConsumerStatefulWidget {
  const _PieceDialog({
    required this.scoreId,
    required this.title,
    required this.initialMode,
    required this.onPlay,
    required this.opening,
  });

  final String scoreId;
  final String title;
  final LeaderboardMode initialMode;
  final VoidCallback? onPlay;
  final Widget? opening;

  @override
  ConsumerState<_PieceDialog> createState() => _PieceDialogState();
}

class _PieceDialogState extends ConsumerState<_PieceDialog> {
  late LeaderboardMode _mode = widget.initialMode;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    // The size never depends on the content: switching modes, or the answer
    // arriving, moves nothing.
    return Dialog(
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.all(18),
      child: SizedBox(
        key: const Key('piece-ranking'),
        width: compact ? 680 : 620,
        height: compact ? 404 : 760,
        child: compact ? _phone(context) : _large(context),
      ),
    );
  }

  Widget _large(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(30, 22, 20, 0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _title(context)),
            _close(context),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(30, 22, 30, 22),
        child: _tabs(),
      ),
      Expanded(child: _list()),
      ColoredBox(
        color: context.tokens.raised,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 31),
          child: Row(
            children: [
              Expanded(
                child: _OwnPlace(scoreId: widget.scoreId, mode: _mode),
              ),
              if (widget.onPlay != null) _playButton(context),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _phone(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(
        width: 262,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.opening case final opening?) ...[
                SizedBox(height: 96, child: opening),
                const SizedBox(height: Gaps.sm),
              ],
              _title(context),
              const SizedBox(height: Gaps.sm),
              _tabs(),
              const SizedBox(height: Gaps.md),
              Card(
                color: context.tokens.raised,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: Gaps.xs,
                    children: [
                      _OwnPlace(scoreId: widget.scoreId, mode: _mode),
                      if (widget.onPlay != null) _playButton(context),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 7, 7, 3),
              child: _close(context),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(right: Gaps.sm),
                child: _list(),
              ),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _title(BuildContext context) {
    final compact = context.metrics.compact;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: context.type.title(compact ? TitleSize.s20 : TitleSize.s30),
        ),
        Text(
          LeaderboardText.of(context).l10n.leaderboardOfPiece,
          style: context.type.muted(compact ? TextSize.s13 : TextSize.s16),
        ),
      ],
    );
  }

  Widget _close(BuildContext context) => IconButton(
    tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
    icon: const Icon(Icons.close),
    onPressed: () => Navigator.of(context).pop(),
  );

  Widget _tabs() =>
      _ModeTabs(mode: _mode, onChanged: (mode) => setState(() => _mode = mode));

  Widget _list() => _Ranking(scoreId: widget.scoreId, mode: _mode);

  Widget _playButton(BuildContext context) => ButtonScale(
    size: ButtonSize.medium,
    child: FilledButton.icon(
      icon: const Icon(Icons.play_arrow),
      label: Text(LeaderboardText.of(context).l10n.leaderboardReplay),
      onPressed: () {
        Navigator.of(context).pop();
        widget.onPlay!();
      },
    ),
  );
}

class _ModeTabs extends StatelessWidget {
  const _ModeTabs({required this.mode, required this.onChanged});

  final LeaderboardMode mode;
  final ValueChanged<LeaderboardMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return SegmentedTabs(
      values: LeaderboardMode.values,
      selected: mode,
      labelOf: LeaderboardText.of(context).mode,
      onSelected: onChanged,
      onCard: true,
      expand: true,
      height: compact ? 44 : 52,
      textSize: compact ? TextSize.s14 : TextSize.s16,
    );
  }
}

/// The viewer's own rank and personal best — always shown once they have
/// played, even when they are private and therefore not listed to others.
class _OwnPlace extends ConsumerWidget {
  const _OwnPlace({required this.scoreId, required this.mode});

  final String scoreId;
  final LeaderboardMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = LeaderboardText.of(context);
    final compact = context.metrics.compact;
    final board = ref.watch(leaderboardProvider(scoreId, mode)).valueOrNull;
    if (board == null) return const SizedBox.shrink();
    final own = board.own;
    final place = own == null ? null : text.placeOf(own.rank, board.total);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (compact)
          Text(
            text.l10n.leaderboardYourStanding,
            style: context.type.muted(TextSize.s13, weight: FontWeight.w600),
          ),
        Text(
          switch (place) {
            null => text.l10n.leaderboardNoPlace,
            final place when compact => place,
            final place => text.l10n.leaderboardYourPlace(place),
          },
          style: compact && place != null
              ? context.type.title(TitleSize.s25)
              : context.type.title(
                  compact ? TitleSize.s16 : TitleSize.s22,
                  weight: FontWeight.w700,
                ),
        ),
        if (own != null)
          Text(
            compact
                ? text.l10n.leaderboardRecordShort(text.percent(own.subscore))
                : text.l10n.leaderboardRecord(text.percent(own.subscore)),
            style: context.type.text(
              compact ? TextSize.s14 : TextSize.s16,
              weight: FontWeight.w600,
              color: context.tokens.accent,
            ),
          ),
      ],
    );
  }
}

/// [_OwnPlace] on a card, where the ranking is part of a longer page.
class _OwnLine extends ConsumerWidget {
  const _OwnLine({required this.scoreId, required this.mode});

  final String scoreId;
  final LeaderboardMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final own = ref.watch(leaderboardProvider(scoreId, mode)).valueOrNull?.own;
    if (own == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: Gaps.sm),
      child: Card(
        color: context.tokens.raised,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: _OwnPlace(scoreId: scoreId, mode: mode),
        ),
      ),
    );
  }
}

/// The ranked public entries, or what stands for them.
class _Ranking extends ConsumerWidget {
  const _Ranking({
    required this.scoreId,
    required this.mode,
    this.shrinkWrap = false,
  });

  final String scoreId;
  final LeaderboardMode mode;
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = LeaderboardText.of(context);
    final compact = context.metrics.compact;
    final provider = leaderboardProvider(scoreId, mode);
    return ref
        .watch(provider)
        .when(
          loading: () =>
              const Center(heightFactor: 2, child: CircularProgressIndicator()),
          error: (_, _) => _Message(
            text: text.l10n.leaderboardError,
            action: TextButton(
              onPressed: () => ref.invalidate(provider),
              child: Text(text.l10n.leaderboardRetry),
            ),
          ),
          data: (board) {
            if (board.entries.isEmpty) {
              return board.own == null
                  ? _Message(text: text.l10n.leaderboardEmpty)
                  : const SizedBox.shrink();
            }
            final self = ref.watch(currentUserIdProvider);
            return ListView.builder(
              shrinkWrap: shrinkWrap,
              padding: EdgeInsets.zero,
              itemCount: board.entries.length,
              itemBuilder: (context, index) {
                final entry = board.entries[index];
                final isPlayer = board.isViewer(entry) || entry.userId == self;
                final name = text.name(entry.label, isPlayer: isPlayer);
                return RankRow(
                  rank: entry.rank,
                  name: name,
                  initialOf: entry.label,
                  value: text.percent(entry.subscore),
                  minHeight: compact ? 50 : 58,
                  isPlayer: isPlayer,
                  tapHint: text.l10n.leaderboardSeeProfile(name),
                  // A panel, not a page: the player comes back to exactly the
                  // board they were reading. Never on themselves.
                  onTap: isPlayer
                      ? null
                      : () => showPlayerProfilePanel(
                          context,
                          userId: entry.userId,
                        ),
                );
              },
            );
          },
        );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text, this.action});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(Gaps.xl),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      spacing: Gaps.sm,
      children: [
        Text(
          text,
          textAlign: TextAlign.center,
          style: context.type.muted(TextSize.s15),
        ),
        ?action,
      ],
    ),
  );
}
