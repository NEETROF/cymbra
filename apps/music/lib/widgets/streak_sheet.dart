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
import 'package:intl/intl.dart';

import '../components/buttons.dart';
import '../components/day_strip.dart';
import '../components/raised_box.dart';
import '../l10n/gen/app_localizations.dart';
import '../services/streak_service.dart';
import '../state/app_theme_choice.dart';
import '../state/curator_profile_notifier.dart';
import '../state/now_provider.dart';
import '../state/play_activity.dart';
import '../state/play_activity_notifier.dart';
import '../state/session_notifier.dart';
import '../state/streak_notifier.dart';
import '../state/streak_week.dart';
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import '../theme/redesign_theme.dart';
import 'streak_headline.dart';

/// Opens the streak window (change: restyle-music-app). It may be called from a
/// screen that still has the former look: the window brings its own theme.
Future<void> showStreakSheet(BuildContext context) {
  final brightness = ProviderScope.containerOf(context, listen: false)
      .read(appThemeChoiceNotifierProvider)
      .resolve(MediaQuery.platformBrightnessOf(context));
  return showDialog<void>(
    context: context,
    barrierColor: redesignThemeData(
      brightness,
      context.metrics,
    ).dialogTheme.barrierColor,
    builder: (_) => const RedesignTheme(child: StreakSheet()),
  );
}

/// The streak: where it stands, and how to save it when one day was missed. The
/// points are only spent by the button that says so.
///
/// Drawings: `Refonte-serie-en-cours-*`, `Refonte-serie-a-reprendre-*`,
/// `Refonte-serie-courte-*`.
class StreakSheet extends ConsumerWidget {
  const StreakSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    // A guest has no server-owned standing. Saying so beats rendering a zero,
    // which reads like a run that was lost rather than one never started.
    if (!ref.watch(canUseOnlineServicesProvider)) {
      return _Frame(
        key: const Key('streak-sheet-guest'),
        header: _Title(l10n.streakSheetTitle),
        children: [_Paragraph(l10n.streakSheetGuest)],
      );
    }
    final compact = context.metrics.compact;
    final streak = ref.watch(streakProvider).valueOrNull ?? StreakView.none;
    if (streak.hasRecoveryToShow) return _Recovery(streak: streak);
    return _Frame(
      key: const Key('streak-sheet'),
      header: Padding(
        padding: EdgeInsets.symmetric(vertical: compact ? 6 : 9),
        child: StreakHeadline(streak: streak, inDialog: true),
      ),
      children: [
        _Week(streak: streak),
        Padding(
          padding: EdgeInsets.only(
            top: compact ? 8 : 10,
            bottom: compact ? 10 : 30,
          ),
          child: _TodayStatus(streak: streak),
        ),
      ],
    );
  }
}

/// Whether today counts already, and what to do next.
class _TodayStatus extends StatelessWidget {
  const _TodayStatus({required this.streak});
  final StreakView streak;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final done = streak.playedToday;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: compact ? 4 : 8,
      children: [
        Row(
          spacing: Gaps.sm,
          children: [
            Icon(
              done ? Icons.check_circle : Icons.local_fire_department,
              size: compact ? 20 : 26,
              color: done ? tokens.success : tokens.accent,
            ),
            Expanded(
              child: Text(
                done
                    ? l10n.streakSecuredTitle
                    : streak.hasStreak
                    ? l10n.streakKeepToday(streak.current)
                    : l10n.streakStartToday,
                style: context.type.title(
                  compact ? TitleSize.s16 : TitleSize.s21,
                  weight: FontWeight.w700,
                  color: done ? tokens.success : null,
                ),
              ),
            ),
          ],
        ),
        _Paragraph(
          done
              ? l10n.streakSecuredText(streak.current + 1)
              : l10n.streakWhatCounts,
        ),
      ],
    );
  }
}

/// One day was missed: the points can still save the streak, or they fall short.
/// The offer stays when the balance does, so the player can tell "too poor" from
/// "too late".
class _Recovery extends ConsumerWidget {
  const _Recovery({required this.streak});
  final StreakView streak;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final cost = streak.recoverCost;
    final days = streak.recoverableStreak;
    final short = streak.unaffordable;
    final balance = ref
        .watch(curatorProfileProvider)
        .valueOrNull
        ?.spendableBalance;
    void close() => Navigator.of(context).maybePop();
    return _Frame(
      key: const Key('streak-sheet'),
      header: Column(
        key: const Key('streak-sheet-recovery'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Title(l10n.streakStoppedTitle),
          Text(
            short
                ? l10n.streakShortLead(cost, days)
                : l10n.streakResumeLead(days),
            style: context.type.muted(compact ? TextSize.s15 : TextSize.s18),
          ),
        ],
      ),
      children: [
        _Week(streak: streak),
        _Price(cost: cost, balance: balance, short: short),
        _Paragraph(
          short
              ? l10n.streakShortNote(streak.longest)
              : l10n.streakResumeNote(streak.longest),
        ),
        SizedBox(height: compact ? 6 : 0),
        ButtonScale(
          size: ButtonSize.large,
          child: OverflowBar(
            alignment: MainAxisAlignment.end,
            overflowAlignment: OverflowBarAlignment.end,
            spacing: Gaps.md,
            overflowSpacing: Gaps.sm,
            children: short
                ? [
                    _MainAction(
                      width: compact ? 170 : 210,
                      child: FilledButton(
                        key: const Key('streak-sheet-understood'),
                        onPressed: close,
                        child: Text(l10n.streakUnderstood),
                      ),
                    ),
                  ]
                : [
                    TextButton(
                      key: const Key('streak-sheet-not-now'),
                      style: cymbraButtonStyle(
                        context.tokens,
                        context.metrics,
                        size: ButtonSize.large,
                        background: Colors.transparent,
                        foreground: context.tokens.text,
                      ),
                      onPressed: close,
                      child: Text(l10n.streakNotNow),
                    ),
                    _MainAction(
                      width: compact ? 230 : 270,
                      child: FilledButton(
                        key: const Key('streak-sheet-recover'),
                        onPressed: () {
                          // The outcome is said by the listener of the home, which
                          // reacts to the state: nothing is awaited here.
                          unawaited(
                            ref.read(streakProvider.notifier).recover(),
                          );
                          close();
                        },
                        child: Text(l10n.streakResume),
                      ),
                    ),
                  ],
          ),
        ),
      ],
    );
  }
}

/// Gives the main action its drawn width; a longer text takes what it needs.
class _MainAction extends StatelessWidget {
  const _MainAction({required this.width, required this.child});

  final double width;
  final Widget child;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(minWidth: width),
    child: child,
  );
}

/// The price next to what the player has. The balance is left out until known.
class _Price extends StatelessWidget {
  const _Price({
    required this.cost,
    required this.balance,
    required this.short,
  });

  final int cost;
  final int? balance;
  final bool short;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final size = compact ? TextSize.s15 : TextSize.s18;
    return RaisedBox(
      child: Row(
        spacing: Gaps.md,
        children: [
          Expanded(
            child: switch (balance) {
              null => const SizedBox.shrink(),
              final balance => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.streakBalance(balance),
                    style: context.type.text(size, weight: FontWeight.w700),
                  ),
                  if (short)
                    Text(
                      key: const Key('streak-sheet-short'),
                      l10n.streakBalanceMissing(cost - balance),
                      style: context.type.text(size, color: tokens.error),
                    )
                  else
                    Text(
                      l10n.streakBalanceAfter(balance - cost),
                      style: context.type.muted(size),
                    ),
                ],
              ),
            },
          ),
          Text(
            l10n.pointsAmount(cost),
            style: context.type.title(
              compact ? TitleSize.s20 : TitleSize.s28,
              color: short ? tokens.mutedText : tokens.accent,
            ),
          ),
        ],
      ),
    );
  }
}

/// The last seven days.
class _Week extends ConsumerWidget {
  const _Week({required this.streak});
  final StreakView streak;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final user = ref.watch(currentUserIdProvider);
    final activity = user == null
        ? null
        : ref.watch(playActivityProvider(user)).valueOrNull;
    final initials = MaterialLocalizations.of(context).narrowWeekdays;
    final fullDay = DateFormat.EEEE(l10n.localeName);
    final week = streakWeek(
      streak,
      ref.watch(nowFnProvider)(),
      activity: activity ?? PlayActivity.empty,
    );
    return DayStrip(
      days: [
        for (final (:day, :played, :missed, :isToday) in week)
          StripDay(
            letter: initials[day.weekday % 7],
            state: played
                ? StripDayState.played
                : missed
                ? StripDayState.missed
                : StripDayState.idle,
            isToday: isToday,
            caption: isToday
                ? l10n.streakDayToday
                : missed
                ? l10n.streakDayMissed
                : null,
            semanticLabel: [
              isToday ? l10n.streakDayToday : fullDay.format(day),
              if (played) l10n.streakDayPlayed,
              if (missed) l10n.streakDayMissed,
            ].join(', '),
          ),
      ],
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      style: context.type.title(
        context.metrics.compact ? TitleSize.s24 : TitleSize.s36,
      ),
    ),
  );
}

class _Paragraph extends StatelessWidget {
  const _Paragraph(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: context.type.muted(
      context.metrics.compact ? TextSize.s14 : TextSize.s18,
    ),
  );
}

/// The window itself: a header with the cross at its end, then the blocks. It
/// scrolls, since the tallest one does not fit the smallest phones.
class _Frame extends StatelessWidget {
  const _Frame({required this.header, required this.children, super.key});

  final Widget header;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final padding = context.metrics.dialogPadding;
    return Dialog(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: compact ? 600 : 620),
        child: SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              padding,
              compact ? 12 : 28,
              padding,
              compact ? 18 : 32,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: compact ? 14 : 26,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: header),
                    // The cross ends with the blocks, not its touch area.
                    Transform.translate(
                      offset: const Offset(Gaps.md, -Gaps.xs),
                      child: IconButton(
                        key: const Key('streak-sheet-close'),
                        icon: const Icon(Icons.close),
                        color: context.tokens.mutedText,
                        tooltip: AppLocalizations.of(context).streakSheetClose,
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                    ),
                  ],
                ),
                ...children,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
