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

import '../components/floating_notices.dart';
import '../l10n/gen/app_localizations.dart';
import '../services/streak_service.dart';
import '../state/streak_notifier.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/redesign_theme.dart';
import 'app_snackbar.dart';
import 'streak_sheet.dart';

/// What the app says about the streak without being asked: a reminder at the
/// bottom of [child] when it is about to be lost, or when it can still be saved,
/// and how a recovery went (changes: add-practice-streak, restyle-music-app).
///
/// Nothing here opens a window or spends anything. The reminder follows the
/// streak, so it goes by itself once the player has played.
class StreakListener extends ConsumerWidget {
  const StreakListener({required this.child, this.onPlay, super.key});

  final Widget child;

  /// Starts something to play. Without it, the reminder leads back to the first
  /// page of the app.
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(
      streakProvider,
      (previous, next) => _reportOutcome(context, ref, previous, next),
    );
    return Stack(
      fit: StackFit.passthrough,
      children: [
        child,
        Positioned.fill(
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                Gaps.md,
                Gaps.md,
                Gaps.md,
                context.metrics.compact ? 14 : 28,
              ),
              child: Align(
                alignment: Alignment.bottomCenter,
                child: _StreakReminder(onPlay: onPlay),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Surfaces the result of a recovery the player confirmed. Only a transition
  /// out of `loading` on a spend that was started counts, so an ordinary reload
  /// never reports anything.
  void _reportOutcome(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<StreakView>? previous,
    AsyncValue<StreakView> next,
  ) {
    final restored = ref.read(streakRecoveryPendingProvider);
    if (restored == 0 || previous is! AsyncLoading) return;
    final l10n = AppLocalizations.of(context);
    final String message;
    switch (next) {
      case AsyncData(:final value) when value.playedToday:
        message = l10n.streakRecovered(restored);
      case AsyncError(:final error):
        // Refused (too late, balance moved, offline). The cause is logged; the
        // player sees a localized message, never a gRPC string.
        debugPrint('streak recovery failed: $error');
        message = l10n.streakRecoverFailed;
      case _:
        return;
    }
    ref.read(streakRecoveryPendingProvider.notifier).clear();
    showAppSnackBar(ScaffoldMessenger.of(context), message);
  }
}

/// The reminder due now, if any.
///
/// Drawings: `Refonte-serie-rappel-*`. The one for a broken streak takes the
/// same shape (spec: "in the same place as the reminder of a streak at risk").
class _StreakReminder extends ConsumerWidget {
  const _StreakReminder({required this.onPlay});
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final streak = ref.watch(streakProvider).valueOrNull;
    if (streak == null) return const SizedBox.shrink();

    if (ref.watch(streakRecoveryCueDueProvider)) {
      final run = streak.recoverableStreak;
      return RedesignTheme(
        child: ReminderPill(
          key: const Key('streak-stopped-banner'),
          icon: Icons.local_fire_department,
          text: l10n.streakStoppedBanner(run),
          actionLabel: l10n.streakBannerSee,
          onAction: () => unawaited(showStreakSheet(context)),
          // Silences this break only; the window still offers the recovery.
          onClose: () => unawaited(
            ref.read(streakRecoveryCueProvider.notifier).silence(run),
          ),
        ),
      );
    }

    if (streak.atRisk && !ref.watch(streakNudgeShownProvider)) {
      final nudge = ref.read(streakNudgeShownProvider.notifier);
      return RedesignTheme(
        child: ReminderPill(
          key: const Key('streak-reminder-banner'),
          icon: Icons.local_fire_department,
          text: l10n.streakKeepToday(streak.current),
          actionLabel: l10n.streakPlay,
          onAction: () {
            nudge.mark();
            final play = onPlay;
            if (play != null) return play();
            Navigator.of(context).popUntil((route) => route.isFirst);
          },
          onClose: nudge.mark,
        ),
      );
    }
    return const SizedBox.shrink();
  }
}
