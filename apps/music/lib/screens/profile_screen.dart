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

import '../analytics/usage_actions.dart';
import '../components/buttons.dart';
import '../components/round_button.dart';
import '../components/see_all_link.dart';
import '../components/status_line.dart';
import '../l10n/gen/app_localizations.dart';
import '../layout/device_class.dart';
import '../services/curator_rewards_service.dart';
import '../services/profile_service.dart';
import '../services/streak_service.dart';
import '../state/achievements_notifier.dart';
import '../state/app_area.dart';
import '../state/app_locale.dart';
import '../state/badge_progress.dart';
import '../state/curator_profile_notifier.dart';
import '../state/kept_profile.dart';
import '../state/now_provider.dart';
import '../state/play_activity.dart';
import '../state/play_activity_notifier.dart';
import '../state/points_movement.dart' show dayKind, shortDay, shortTime;
import '../state/profile_notifier.dart';
import '../state/session_notifier.dart';
import '../state/streak_notifier.dart';
import '../state/sync_line.dart';
import '../state/usage_tracking_notifier.dart';
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import '../theme/redesign_theme.dart';
import '../widgets/badge_texts.dart';
import '../widgets/global_standing_section.dart';
import '../widgets/level_progress.dart';
import '../widgets/play_heatmap.dart';
import '../widgets/section_retry.dart';
import '../widgets/streak_headline.dart';
import '../widgets/streak_sheet.dart';
import 'badges_screen.dart';
import 'open_area.dart';
import 'points_screen.dart';
import 'settings/settings_groups.dart';
import 'settings/settings_listeners.dart';
import 'settings_screen.dart';

/// A player's profile (changes: add-play-activity-profile, restyle-music-app).
/// Without a [userId] it is the signed-in player's own: streak, points, ranking
/// and badges. Another player's shows only the public fields.
///
/// Drawings: `Refonte-profil-*`, `Refonte-aide-profil-debout-*`.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, this.userId});

  /// The player to show; `null` = the signed-in user's own profile.
  final String? userId;

  @override
  Widget build(BuildContext context) =>
      RedesignTheme(child: _Page(userId: userId));
}

class _Page extends ConsumerWidget {
  const _Page({required this.userId});
  final String? userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final currentUserId = ref.watch(currentUserIdProvider);
    final targetId = userId ?? currentUserId;
    // A live session whose account has not resolved yet is a TEMPORARY state
    // (change: fix-session-account-retry): saying "this profile isn't available"
    // there would be false. Another player's unavailable profile keeps it.
    final unresolvedSelf =
        targetId == currentUserId &&
        ref.watch(sessionNotifierProvider).accountUnresolved &&
        !(targetId != null &&
            ref.watch(playerProfileProvider(targetId)).hasValue) &&
        ref.watch(shownKeptProfileProvider) == null;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: unresolvedSelf
            // The retry is fired, never awaited: this page watches
            // [currentUserIdProvider] and rebuilds once the account lands.
            ? _Message(
                l10n.profileIdentityUnresolved,
                isSelf: true,
                onRetry: () =>
                    ref.read(sessionNotifierProvider.notifier).refreshAccount(),
              )
            : targetId != null
            ? _ProfileBody(
                targetId: targetId,
                isSelf: targetId == currentUserId,
              )
            : _Message(l10n.profileUnavailable, isSelf: true),
      ),
    );
  }
}

/// The arrow back. Opened over another page, the profile leads back to it. As
/// an area it has no page to go back to, although the home stays under it (the
/// route says so): on a phone, whose menu does not hold the profile, the
/// player's [own] one leads back to the home. Elsewhere the menu is enough.
class _Back extends ConsumerWidget {
  const _Back({required this.own});

  final bool own;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overPage = ModalRoute.of(context)?.impliesAppBarDismissal ?? false;
    final toHome = !overPage && own && context.metrics.compact;
    if (!overPage && !toHome) return const SizedBox.shrink();
    return IconButton(
      key: const Key('page-back'),
      icon: const Icon(Icons.arrow_back),
      tooltip: toHome
          ? AppLocalizations.of(context).backToHome
          : MaterialLocalizations.of(context).backButtonTooltip,
      onPressed: () => unawaited(
        toHome
            ? goToArea(context, ref, AppArea.play)
            : Navigator.maybePop(context),
      ),
    );
  }
}

/// Opens the settings, on every state of the player's own page. The menu and,
/// on a phone, the home lead there too.
class _SettingsButton extends StatelessWidget {
  const _SettingsButton();

  @override
  Widget build(BuildContext context) => IconButton(
    key: const Key('profile-settings'),
    icon: const Icon(Icons.settings),
    iconSize: context.metrics.compact ? 24 : 28,
    tooltip: AppLocalizations.of(context).profileSettings,
    onPressed: () => openSettings(context),
  );
}

/// The page when there is no profile to show: why, and what can be done.
class _Message extends StatelessWidget {
  const _Message(this.text, {this.isSelf = false, this.onRetry});

  final String text;
  final bool isSelf;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => _NoProfile(
    isSelf: isSelf,
    settings: isSelf,
    child: SingleChildScrollView(
      child: Column(
        spacing: Gaps.lg,
        children: [
          Text(text, textAlign: TextAlign.center),
          if (onRetry != null)
            FilledButton(
              key: const Key('profile-retry'),
              onPressed: onRetry,
              child: Text(AppLocalizations.of(context).retry),
            ),
        ],
      ),
    ),
  );
}

/// [child] in the middle, under the ways out of the page.
class _NoProfile extends StatelessWidget {
  const _NoProfile({
    required this.isSelf,
    this.settings = false,
    required this.child,
  });

  final bool isSelf;
  final bool settings;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final margin = _pageMargin(context);
    final phone = isSelf && context.metrics.compact;
    return Padding(
      padding: phone ? margin.copyWith(left: _phoneArrowLeft) : margin,
      child: Column(
        children: [
          SizedBox(
            height: phone ? _PhoneLayout._headerHeight : null,
            child: Row(
              children: [
                if (phone)
                  const SizedBox.square(
                    dimension: CymbraMetrics.touch,
                    child: _Back(own: true),
                  )
                else
                  _Back(own: isSelf),
                const Spacer(),
                if (settings) const _SettingsButton(),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              // Back in the margin, which the arrow stands out of.
              padding: EdgeInsets.only(
                left: phone ? margin.left - _phoneArrowLeft : 0,
              ),
              child: Center(child: child),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileBody extends ConsumerWidget {
  const _ProfileBody({required this.targetId, required this.isSelf});

  final String targetId;
  final bool isSelf;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Usage telemetry (change: add-feature-usage-analytics): record a view of
    // ANOTHER player's profile once it loads, never a self-view. The notifier
    // gates the emission on consent.
    if (!isSelf) {
      ref.listen(playerProfileProvider(targetId), (_, next) {
        if (next is AsyncData) {
          ref
              .read(usageTrackingNotifierProvider.notifier)
              .record(UsageActions.profileView, subjectId: targetId);
        }
      });
    }
    final kept = isSelf ? ref.watch(shownKeptProfileProvider) : null;
    if (isSelf) ref.watch(profileKeeperProvider);
    return ref
        .watch(playerProfileProvider(targetId))
        .orKept(kept?.profile)
        .when(
          loading: () => isSelf && context.metrics.compact
              ? const _NoProfile(
                  isSelf: true,
                  child: CircularProgressIndicator(),
                )
              : const Center(child: CircularProgressIndicator()),
          // Fail-closed on the server: another player's private profile reads as
          // an error. One's own is never refused, so there the read failed.
          error: (_, _) => isSelf
              ? _Message(
                  AppLocalizations.of(context).profileLoadError,
                  isSelf: true,
                  onRetry: () =>
                      ref.invalidate(playerProfileProvider(targetId)),
                )
              : _Message(AppLocalizations.of(context).profileUnavailable),
          data: (profile) {
            final header = _Header(profile: profile, isSelf: isSelf);
            final activity = _ActivityCard(targetId: targetId, isSelf: isSelf);
            if (!isSelf) {
              return _OtherPlayer(header: header, activity: activity);
            }
            return AccountActionsListener(
              child: Stack(
                children: [
                  context.metrics.compact
                      ? _PhoneLayout(header: header, activity: activity)
                      : _LargeLayout(header: header, activity: activity),
                  const _PointsSeenListener(),
                ],
              ),
            );
          },
        );
  }
}

/// Margins of the page, per format.
EdgeInsets _pageMargin(BuildContext context) => context.isUpright
    ? const EdgeInsets.fromLTRB(28, 20, 24, 32)
    : context.byFormat(
        phone: const EdgeInsets.fromLTRB(16, 14, 8, 14),
        tablet: const EdgeInsets.fromLTRB(28, 28, 28, 24),
        desktop: const EdgeInsets.fromLTRB(32, 28, 32, 28),
      );

/// Margin of the words in a card.
double _cardMargin(BuildContext context) => context.metrics.compact
    ? 16
    : context.isUpright
    ? 24
    : 28;

/// The arrow of a phone stands out of the margin, its sign near the edge.
const _phoneArrowLeft = 6.0;

class _OtherPlayer extends StatelessWidget {
  const _OtherPlayer({required this.header, required this.activity});

  final Widget header;
  final Widget activity;

  @override
  Widget build(BuildContext context) => ListView(
    padding: _pageMargin(context),
    children: [
      header,
      SizedBox(height: context.metrics.compact ? 12 : 26),
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: activity,
        ),
      ),
    ],
  );
}

/// What is still to send, only while there is something to say (change:
/// add-music-sync-line).
///
/// Drawings: `Refonte-profil-synchro-*`.
class _SyncLine extends ConsumerWidget {
  const _SyncLine();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final tokens = context.tokens;
    final (:phase, :count) = ref.watch(syncLineProvider);
    final kept = ref.watch(shownKeptProfileProvider);
    final note = kept == null ? null : _keptNote(l10n, ref, kept.savedAt);
    void send() => ref.read(syncLineProvider.notifier).sendNow();
    return switch (phase) {
      SyncPhase.hidden when note != null => StatusLine(
        icon: Icons.wifi_off,
        iconColor: tokens.leftHand,
        label: l10n.homeOffline,
        note: note,
      ),
      SyncPhase.hidden => const SizedBox.shrink(),
      SyncPhase.waiting => StatusLine(
        icon: Icons.cloud_upload_rounded,
        iconColor: tokens.accent,
        label: l10n.syncWaiting(count),
        action: l10n.syncSend,
        onPressed: send,
      ),
      SyncPhase.sending => StatusLine(
        icon: Icons.sync_rounded,
        iconColor: tokens.accent,
        label: l10n.syncSending,
      ),
      SyncPhase.done => StatusLine(
        icon: Icons.check_circle_rounded,
        iconColor: tokens.success,
        label: l10n.syncDone,
      ),
      SyncPhase.offline => StatusLine(
        icon: Icons.cloud_off_rounded,
        iconColor: tokens.mutedText,
        label: l10n.syncOffline(count),
        note: note,
      ),
      SyncPhase.failed => StatusLine(
        icon: Icons.cloud_upload_rounded,
        iconColor: tokens.accent,
        label: l10n.syncFailed,
        note: l10n.syncFailedNote,
        action: l10n.syncRetry,
        onPressed: send,
      ),
    };
  }

  static String _keptNote(AppLocalizations l10n, WidgetRef ref, DateTime at) {
    final now = ref.watch(nowFnProvider)();
    return l10n.profileKept(
      dayKind(at, now),
      shortDay(l10n, at, now),
      shortTime(l10n, at),
    );
  }
}

bool _hasSyncLine(WidgetRef ref) {
  final waits = ref.watch(
    syncLineProvider.select((s) => s.phase != SyncPhase.hidden),
  );
  final kept = ref.watch(shownKeptProfileProvider) != null;
  return waits || kept;
}

extension<T> on AsyncValue<T> {
  /// What is [kept] stands in for what cannot be read.
  AsyncValue<T> orKept(T? kept) => kept == null ? this : AsyncData(kept);
}

/// Two columns that fill the height of the phone.
class _PhoneLayout extends ConsumerWidget {
  const _PhoneLayout({required this.header, required this.activity});

  final Widget header;
  final Widget activity;

  static const _gap = 12.0;
  static const _headerHeight = 48.0;
  static const _levelHeight = 132.0;

  /// The line of what is still to send, with the gaps around it.
  static const _syncHeight = 64.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasSyncLine = _hasSyncLine(ref);
    final margin = _pageMargin(context);
    // Only the header, with its arrow, stands out of the margin.
    Widget inMargin(Widget child) => Padding(
      padding: EdgeInsets.only(left: margin.left - _phoneArrowLeft),
      child: child,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight - margin.vertical;
        Widget fill(double above, Widget child) => ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: (height - above - _gap).clamp(0, double.infinity),
          ),
          child: child,
        );
        final left = Column(
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: _headerHeight),
              child: header,
            ),
            if (hasSyncLine)
              inMargin(
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: _SyncLine(),
                ),
              )
            else
              const SizedBox(height: _gap),
            inMargin(
              fill(
                _headerHeight + (hasSyncLine ? _syncHeight - _gap : 0),
                activity,
              ),
            ),
          ],
        );
        final right = Column(
          spacing: _gap,
          children: [
            const _LevelCard(minHeight: _levelHeight),
            fill(_levelHeight, const _SoonCard()),
          ],
        );
        return SingleChildScrollView(
          padding: margin.copyWith(left: _phoneArrowLeft),
          child: constraints.maxWidth < 620
              ? Column(spacing: _gap, children: [left, inMargin(right)])
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: _gap,
                  children: [
                    Expanded(child: left),
                    SizedBox(width: 350, child: right),
                  ],
                ),
        );
      },
    );
  }
}

/// The streak and the points side by side, then the badges.
class _LargeLayout extends ConsumerWidget {
  const _LargeLayout({required this.header, required this.activity});

  final Widget header;
  final Widget activity;

  /// Under it the line goes below the name, which it would leave no room.
  static const _besideName = 800.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasSyncLine = _hasSyncLine(ref);
    final tablet = context.byFormat(phone: false, tablet: true, desktop: false);
    final upright = context.isUpright;
    final cardHeight = tablet ? 420.0 : 400.0;
    final levelHeight = upright ? 164.0 : (tablet ? 246.0 : 214.0);
    final gap = upright ? 16.0 : 20.0;
    final left = ConstrainedBox(
      // One under the other, each card is as high as what it holds.
      constraints: BoxConstraints(minHeight: upright ? 0 : cardHeight),
      child: activity,
    );
    final right = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: gap,
      children: [
        _LevelCard(minHeight: levelHeight),
        // The season standing (change: add-global-leaderboard) and its way to
        // the community. A private player sees it too: only others do not.
        ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: upright ? 84 : cardHeight - levelHeight - gap,
          ),
          child: const GlobalStandingSection(),
        ),
      ],
    );
    return SingleChildScrollView(
      padding: _pageMargin(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) =>
                hasSyncLine && constraints.maxWidth < _besideName
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: Gaps.md,
                    children: [header, const _SyncLine()],
                  )
                : _SyncBeside(shown: hasSyncLine, child: header),
          ),
          SizedBox(height: upright ? 20 : 26),
          LayoutBuilder(
            builder: (context, constraints) => constraints.maxWidth < 800
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: gap,
                    children: [left, right],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: gap,
                    children: [
                      Expanded(child: left),
                      SizedBox(width: 372, child: right),
                    ],
                  ),
          ),
          const SizedBox(height: 18),
          const _LargeBadges(),
        ],
      ),
    );
  }
}

/// Tells the [_Header] under it to hold the line of what is still to send.
class _SyncBeside extends InheritedWidget {
  const _SyncBeside({required this.shown, required super.child});

  final bool shown;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SyncBeside>()?.shown ?? false;

  @override
  bool updateShouldNotify(_SyncBeside old) => old.shown != shown;
}

class _Header extends StatelessWidget {
  const _Header({required this.profile, required this.isSelf});

  final PlayerProfile profile;
  final bool isSelf;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final handle = profile.handle;
    final name = profile.displayName ?? handle ?? l10n.profileTitle;
    final ownPhone = isSelf && compact;
    return Row(
      children: [
        if (ownPhone) ...[
          const SizedBox.square(
            dimension: CymbraMetrics.touch,
            child: _Back(own: true),
          ),
          const SizedBox(width: 2),
        ] else
          _Back(own: isSelf),
        CircleAvatar(
          radius: ownPhone ? 22 : (compact ? 24 : 36),
          backgroundColor: tokens.accent,
          child: ExcludeSemantics(
            child: Text(
              name.characters.first.toUpperCase(),
              style: context.type.title(
                compact ? TitleSize.s24 : TitleSize.s36,
                color: tokens.onAccent,
              ),
            ),
          ),
        ),
        SizedBox(width: ownPhone ? 10 : (compact ? 12 : 20)),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.title(
                  compact
                      ? TitleSize.s22
                      : context.isUpright
                      ? TitleSize.s38
                      : TitleSize.s36,
                ),
              ),
              if (handle != null)
                Text(
                  '@$handle',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.muted(
                    compact ? TextSize.s13 : TextSize.s16,
                    height: 1.2,
                  ),
                ),
            ],
          ),
        ),
        if (isSelf) ...[
          // The round button of a phone has 2 of its own around it.
          SizedBox(width: compact ? 6 : Gaps.sm),
          if (_SyncBeside.of(context)) ...[
            const _SyncLine(),
            const SizedBox(width: Gaps.lg),
          ],
          _VisibilityButton(current: profile.visibility),
          SizedBox(width: compact ? 4 : 12),
          const _SettingsButton(),
        ],
      ],
    );
  }
}

/// Says who sees the profile and changes it (change: profile-ux). The date of
/// birth is asked for when the server needs it ([AccountActionsListener]).
///
/// On a phone it is an icon alone, which leaves the room to the name. As it does
/// not say what a tap would do, it changes nothing by itself: it opens the
/// settings where the choice is explained.
class _VisibilityButton extends ConsumerWidget {
  const _VisibilityButton({required this.current});

  final String current;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final isPublic = current == 'public';
    final state = isPublic
        ? l10n.profilePublicButton
        : l10n.profilePrivateButton;
    final description = '$state, ${l10n.profileVisibilityChange}';
    final icon = isPublic ? Icons.public : Icons.lock;
    const key = Key('profile-visibility');
    if (context.metrics.compact) {
      return RoundButton(
        key: key,
        icon: icon,
        label: description,
        onPressed: () => openSettings(context, group: SettingsGroup.privacy),
      );
    }
    if (ref.watch(shownKeptProfileProvider) != null) {
      // Who sees the profile is for the server to change.
      return ButtonScale(
        size: ButtonSize.small,
        child: LockedButton(key: key, icon: icon, label: state),
      );
    }
    final changing = ref.watch(profileVisibilityControllerProvider).isLoading;
    return Tooltip(
      message: isPublic ? l10n.profilePublicHint : l10n.profileGoPublicHint,
      child: ButtonScale(
        size: ButtonSize.small,
        child: ElevatedButton.icon(
          key: key,
          icon: Icon(icon, size: 18),
          label: Text(state, semanticsLabel: description),
          onPressed: changing
              ? null
              : () => ref
                    .read(profileVisibilityControllerProvider.notifier)
                    .setVisibility(isPublic ? 'private' : 'public'),
        ),
      ),
    );
  }
}

/// The streak, the days played these last weeks, and the totals.
class _ActivityCard extends ConsumerWidget {
  const _ActivityCard({required this.targetId, required this.isSelf});

  final String targetId;
  final bool isSelf;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final compact = context.metrics.compact;
    final padding = _cardMargin(context);
    final kept = isSelf ? ref.watch(shownKeptProfileProvider) : null;
    final activity = ref
        .watch(playActivityProvider(targetId))
        .orKept(kept?.activity);
    return Card(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isSelf)
                InkWell(
                  key: const Key('profile-streak'),
                  onTap: () => unawaited(showStreakSheet(context)),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      padding,
                      compact ? 12 : 16,
                      padding,
                      compact ? 6 : 10,
                    ),
                    child: StreakHeadline(
                      streak:
                          ref
                              .watch(streakProvider)
                              .orKept(kept?.streak)
                              .valueOrNull ??
                          StreakView.none,
                    ),
                  ),
                )
              else
                SizedBox(height: padding),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: padding),
                child: switch (activity) {
                  AsyncData(:final value) => PlayHeatmap(
                    activity: value,
                    endDate: ref.watch(nowFnProvider)(),
                  ),
                  // The rest of the profile stays when the days cannot be read.
                  AsyncError() => const SizedBox.shrink(),
                  _ => const Center(child: CircularProgressIndicator()),
                },
              ),
            ],
          ),
          if (activity.valueOrNull case final activity?)
            Padding(
              padding: EdgeInsets.fromLTRB(
                padding,
                12,
                padding,
                compact ? 14 : 20,
              ),
              child: _Totals(activity: activity, isSelf: isSelf),
            ),
        ],
      ),
    );
  }
}

class _Totals extends ConsumerWidget {
  const _Totals({required this.activity, required this.isSelf});

  final PlayActivity activity;
  final bool isSelf;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final badges = isSelf ? _badges(ref).valueOrNull : null;
    int? metric(String name) =>
        badges == null ? null : badgeMetric(badges, name);
    final songs = activity.totalSessions;
    // The server's own count when it tells it: the days here are only those of
    // the last year.
    final days =
        metric('days_played') ??
        activity.days.where((day) => day.hasActivity).length;
    final distinct = compact ? null : metric('distinct_pieces');
    final rank = isSelf && compact
        ? ref.watch(ownStandingProvider).valueOrNull?.own?.rank
        : null;
    final upright = context.isUpright;
    return Wrap(
      alignment: upright ? WrapAlignment.spaceBetween : WrapAlignment.start,
      spacing: compact || upright ? 14 : 34,
      runSpacing: Gaps.xs,
      children: [
        _total(context, '$songs', l10n.profileStatPieces(songs)),
        _total(context, '$days', l10n.profileStatDays(days)),
        if (distinct != null)
          _total(
            context,
            '$distinct',
            upright
                ? l10n.profileStatDistinctShort(distinct)
                : l10n.profileStatDistinct(distinct),
          ),
        if (rank != null)
          _total(
            context,
            l10n.profileStatRank(rank),
            l10n.profileStatRankLabel,
          ),
      ],
    );
  }

  Widget _total(BuildContext context, String number, String label) {
    final compact = context.metrics.compact;
    final upright = context.isUpright;
    return Text.rich(
      TextSpan(
        text: number,
        style: context.type.title(
          compact
              ? TitleSize.s15
              : upright
              ? TitleSize.s19
              : TitleSize.s20,
        ),
        children: [
          TextSpan(
            text: ' $label',
            style: context.type.muted(
              compact
                  ? TextSize.s13
                  : upright
                  ? TextSize.s15
                  : TextSize.s16,
            ),
          ),
        ],
      ),
    );
  }
}

/// The level and the points; it leads to the page about them.
class _LevelCard extends ConsumerWidget {
  const _LevelCard({required this.minHeight});
  final double minHeight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final padding = EdgeInsets.symmetric(
      horizontal: _cardMargin(context),
      vertical: compact ? 10 : 18,
    );
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: minHeight,
        minWidth: double.infinity,
      ),
      child: Card(
        child: ref
            .watch(curatorProfileProvider)
            .orKept(ref.watch(shownKeptProfileProvider)?.rewards)
            .when(
              loading: () => const Center(
                heightFactor: 2,
                child: CircularProgressIndicator(),
              ),
              // It must not take the rest of the profile down.
              error: (_, _) => Padding(
                padding: padding,
                child: SectionRetry(
                  text: l10n.pointsLoadError,
                  onRetry: () =>
                      ref.read(curatorProfileProvider.notifier).refresh(),
                ),
              ),
              data: (rewards) => InkWell(
                key: const Key('profile-points'),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const PointsScreen()),
                ),
                child: Padding(
                  padding: padding,
                  child: _content(context, rewards),
                ),
              ),
            ),
      ),
    );
  }

  Widget _content(BuildContext context, CuratorRewardsView rewards) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        LevelProgress(
          rewards: rewards,
          titleSize: compact
              ? TitleSize.s22
              : context.isUpright
              ? TitleSize.s30
              : TitleSize.s32,
        ),
        Row(
          spacing: Gaps.sm,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.pointsAmount(rewards.spendableBalance),
                    style: context.type.title(
                      compact ? TitleSize.s17 : TitleSize.s22,
                      weight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    l10n.pointsToExchange,
                    style: context.type.muted(
                      compact ? TextSize.s13 : TextSize.s15,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ),
            ButtonScale(
              size: ButtonSize.small,
              child: ElevatedButton.icon(
                key: const Key('profile-choose-sound'),
                icon: const Icon(Icons.graphic_eq),
                label: Text(l10n.pointsChooseSound),
                onPressed: () => openSounds(context),
              ),
            ),
          ],
        ),
        if (!compact && !context.isUpright)
          Text(l10n.pointsHowEarned, style: context.type.muted(TextSize.s14)),
      ],
    );
  }
}

void _openBadges(BuildContext context) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(builder: (_) => const BadgesScreen()));

/// The next badges on a phone.
class _SoonCard extends ConsumerWidget {
  const _SoonCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return SizedBox(
      width: double.infinity,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 0, 8),
          child: _badges(ref).when(
            loading: () => const Center(
              heightFactor: 2,
              child: CircularProgressIndicator(),
            ),
            error: (_, _) => Padding(
              padding: const EdgeInsets.fromLTRB(0, 8, 16, 0),
              child: _badgesError(ref, l10n),
            ),
            data: (view) => _content(context, l10n, view),
          ),
        ),
      ),
    );
  }

  Widget _content(
    BuildContext context,
    AppLocalizations l10n,
    AchievementsView view,
  ) => Column(
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              l10n.badgesSoon,
              style: context.type.title(TitleSize.s17, weight: FontWeight.w700),
            ),
          ),
          ButtonScale(
            size: ButtonSize.small,
            child: TextButton(
              key: const Key('profile-badges'),
              onPressed: () => _openBadges(context),
              child: Text(l10n.badgesMine(earnedBadgeCount(view))),
            ),
          ),
        ],
      ),
      for (final tile in nextBadges(view))
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 4, 16, 6),
          child: _NextBadge(tile: tile, languageCode: view.languageCode),
        ),
    ],
  );
}

AsyncValue<AchievementsView> _badges(WidgetRef ref) {
  final kept = ref.watch(shownKeptProfileProvider)?.badges;
  final languageCode = ref.watch(appLocaleProvider).languageCode;
  return ref
      .watch(achievementsProvider)
      .orKept(
        kept == null
            ? null
            : groupAchievements(kept, languageCode: languageCode),
      );
}

Widget _badgesError(WidgetRef ref, AppLocalizations l10n) => SectionRetry(
  text: l10n.achievementsLoadError,
  onRetry: () => ref.read(achievementsProvider.notifier).refresh(),
);

/// A badge about to be earned: its seal and what is left.
class _NextBadge extends StatelessWidget {
  const _NextBadge({required this.tile, required this.languageCode});

  final AchievementTileView tile;
  final String languageCode;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final next = tile.target;
    final name = Text(
      next.labelIn(languageCode),
      textAlign: context.isUpright ? TextAlign.center : null,
      style: context.type.title(
        compact
            ? TitleSize.s15
            : context.isUpright
            ? TitleSize.s17
            : TitleSize.s19,
        weight: FontWeight.w700,
      ),
    );
    final left = Text(
      badgeRemaining(l10n, next),
      style: context.type.muted(compact ? TextSize.s13 : TextSize.s15),
    );
    final count = Text(
      l10n.badgeProgressOf('${next.value}', next.threshold),
      style: context.type.text(TextSize.s15, weight: FontWeight.w600),
    );
    if (context.isUpright) {
      return MergeSemantics(
        child: Column(
          key: Key('next-badge-${tile.id}'),
          children: [
            TileSeal(tile, towardsNext: true, size: 84),
            const SizedBox(height: Gaps.sm),
            name,
            count,
          ],
        ),
      );
    }
    return MergeSemantics(
      child: Row(
        key: Key('next-badge-${tile.id}'),
        spacing: compact ? 14 : 18,
        children: [
          TileSeal(
            tile,
            towardsNext: true,
            size: context.byFormat(phone: 62, desktop: 84, tablet: 96),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (compact)
                  Row(
                    children: [
                      Expanded(child: name),
                      Text(
                        '${next.value} / ${next.threshold}',
                        style: context.type.muted(
                          TextSize.s13,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ],
                  )
                else
                  name,
                left,
                if (!compact) count,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The next badges and the ones already earned, on a large screen.
class _LargeBadges extends ConsumerWidget {
  const _LargeBadges();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return _badges(ref).when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => _badgesError(ref, l10n),
      data: (view) => view.isEmpty
          ? const SizedBox.shrink()
          : _content(context, l10n, view),
    );
  }

  Widget _content(
    BuildContext context,
    AppLocalizations l10n,
    AchievementsView view,
  ) {
    final title = context.type.title(TitleSize.s24, weight: FontWeight.w700);
    final next = nextBadges(view);
    final upright = context.isUpright;
    final places = upright ? 4 : 7;
    final earned = earnedBadges(view, count: places);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (next.isNotEmpty) ...[
          Text(l10n.badgesSoon, style: title),
          const SizedBox(height: Gaps.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: upright ? Gaps.xs : Gaps.xl,
            children: [
              for (final tile in next)
                Expanded(
                  child: _NextBadge(
                    tile: tile,
                    languageCode: view.languageCode,
                  ),
                ),
            ],
          ),
          const SizedBox(height: Gaps.md),
        ],
        Row(
          children: [
            Expanded(
              child: earned.isEmpty
                  ? const SizedBox.shrink()
                  : Text(l10n.badgesEarned, style: title),
            ),
            SeeAllLink(
              key: const Key('profile-badges'),
              label: l10n.badgesAll,
              onPressed: () => _openBadges(context),
            ),
          ],
        ),
        const SizedBox(height: Gaps.xs),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final tile in earned)
              Expanded(child: _earnedBadge(context, view, tile)),
            // As many places, so a single badge does not sit in the middle.
            if (earned.isNotEmpty && earned.length < places)
              Spacer(flex: places - earned.length),
          ],
        ),
      ],
    );
  }

  Widget _earnedBadge(
    BuildContext context,
    AchievementsView view,
    AchievementTileView tile,
  ) => Column(
    spacing: Gaps.sm,
    children: [
      TileSeal(
        tile,
        size: context.isUpright
            ? 80
            : context.byFormat(phone: 72, tablet: 92, desktop: 72),
      ),
      Text(
        tile.badge.labelIn(view.languageCode),
        textAlign: TextAlign.center,
        style: context.type.text(TextSize.s15, weight: FontWeight.w600),
      ),
    ],
  );
}

/// The latest movement of points is seen once the profile shows them, so the dot
/// on the way to the profile goes.
class _PointsSeenListener extends ConsumerWidget {
  const _PointsSeenListener();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final at = ref.watch(
      curatorProfileProvider.select((r) => r.valueOrNull?.newestActivityAt),
    );
    if (at != null) {
      // Past the frame: a provider never changes during a build.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          ref.read(curatorActivitySeenProvider.notifier).markSeen(at);
        }
      });
    }
    return const SizedBox.shrink();
  }
}
