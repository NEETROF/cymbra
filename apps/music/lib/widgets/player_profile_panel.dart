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

import '../components/activity_grid.dart';
import '../components/ranking.dart';
import '../components/side_panel.dart';
import '../l10n/gen/app_localizations.dart';
import '../services/profile_service.dart';
import '../state/now_provider.dart';
import '../state/play_activity.dart';
import '../state/play_activity_notifier.dart';
import '../state/profile_notifier.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_type.dart';
import '../theme/redesign_theme.dart';
import 'play_heatmap.dart';

/// Slide-in **right-hand panel** showing another player's profile, opened by
/// tapping their pseudo on a leaderboard (change: add-global-leaderboard).
///
/// It deliberately does NOT navigate: the board underneath stays mounted and
/// visible behind the scrim, so dismissing the panel returns the user exactly
/// where they were — mid-scroll, on the same mode and season.
///
/// The content is **read-only**: it shows the same allow-listed public fields as
/// another player's profile page (handle/display name, activity, songs played)
/// and never the owner-only controls (visibility, analytics consent, rewards).
Future<void> showPlayerProfilePanel(
  BuildContext context, {
  required String userId,
}) => showSidePanel(
  context,
  title: AppLocalizations.of(context).profileTitle,
  builder: (_) => RedesignTheme(
    child: SidePanel(
      title: AppLocalizations.of(context).profileTitle,
      closeKey: const Key('player-profile-panel-close'),
      child: PlayerProfileView(userId: userId),
    ),
  ),
);

/// Another player's profile, **read-only** — the allow-listed public fields only.
/// Exposed separately from the panel so it can be rendered (and tested) on its own.
class PlayerProfileView extends ConsumerWidget {
  const PlayerProfileView({super.key, required this.userId});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final compact = context.metrics.compact;
    return ref
        .watch(playerProfileProvider(userId))
        .when(
          loading: () => const Padding(
            padding: EdgeInsets.all(Gaps.xxl),
            child: Center(child: CircularProgressIndicator()),
          ),
          // Fail-closed on the server: a private/ineligible target reads as an
          // error, and the panel says so rather than surfacing the raw gRPC
          // failure.
          error: (_, _) => Padding(
            padding: const EdgeInsets.symmetric(vertical: Gaps.xxl),
            child: Text(
              AppLocalizations.of(context).profileUnavailable,
              textAlign: TextAlign.center,
              style: context.type.muted(compact ? TextSize.s14 : TextSize.s17),
            ),
          ),
          data: (profile) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(profile: profile),
              SizedBox(height: compact ? 16 : 44),
              _Activity(userId: userId),
            ],
          ),
        );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.profile});

  final PlayerProfile profile;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final name = profile.displayName ?? profile.handle;
    return Row(
      spacing: compact ? 14 : 20,
      children: [
        InitialDisc(name: name, diameter: compact ? 56 : 76),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (name != null)
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.title(
                    compact ? TitleSize.s22 : TitleSize.s30,
                  ),
                ),
              if (profile.handle case final handle?)
                Text(
                  '@$handle',
                  style: context.type.muted(
                    compact ? TextSize.s14 : TextSize.s17,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Activity extends ConsumerWidget {
  const _Activity({required this.userId});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final size = compact ? TextSize.s14 : TextSize.s17;
    final weeks = compact ? 18 : 20;
    return ref
        .watch(playActivityProvider(userId))
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => const SizedBox.shrink(),
          data: (activity) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.profileTheirActivity,
                style: context.type.text(size, weight: FontWeight.w600),
              ),
              SizedBox(height: compact ? 7 : 16),
              ActivityGrid(
                weeks: _weeks(activity, ref.watch(nowFnProvider)(), weeks),
                gap: compact ? 3 : 4,
                semanticLabel: l10n.profileActivityWeeks(weeks),
              ),
              SizedBox(height: compact ? 9 : 16),
              Text(
                l10n.profileSongsPlayed(activity.totalSessions),
                style: context.type.muted(size, weight: FontWeight.w600),
              ),
            ],
          ),
        );
  }

  /// The last [count] weeks up to [now]; the days still to come stay blank.
  List<List<ActivityDay?>> _weeks(
    PlayActivity activity,
    DateTime now,
    int count,
  ) {
    final today = heatmapDayKey(now);
    final byDay = activity.byDay();
    return [
      for (final week in heatmapColumns(today, count))
        [
          for (final day in week)
            day.isAfter(today) ? null : _dayOf(byDay[heatmapDayKey(day)]),
        ],
    ];
  }

  /// Practice counts as playing, and is told apart in the tooltip.
  ActivityDay _dayOf(DayActivity? day) {
    if (day == null || !day.hasActivity) return (sessions: 0, tooltip: null);
    return (
      sessions: day.count + day.practiceCount,
      tooltip: [
        if (day.count > 0) '${day.avgSyncPct.round()}% · ×${day.count}',
        if (day.practiceCount > 0) '⟳×${day.practiceCount}',
      ].join(' · '),
    );
  }
}
