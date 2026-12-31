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
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../components/day_card.dart';
import '../components/message_dialog.dart';
import '../components/pick_window.dart';
import '../components/piece_title.dart';
import '../courses/course_manifest.dart';
import '../l10n/gen/app_localizations.dart';
import '../painters/celebration_motion.dart';
import '../state/daily_session.dart';
import '../state/day_goal_cue.dart';
import '../state/daily_session_core.dart';
import '../state/today_ledger.dart';
import '../theme/cymbra_metrics.dart';
import 'session_paper.dart';

/// The name of what [activity] is about.
String activityTitle(BuildContext context, SessionActivity activity) {
  final lang = Localizations.localeOf(context).languageCode;
  return switch (activity) {
    LessonActivity(:final lesson) ||
    ReviewActivity(:final lesson) => resolveInline(lesson.title, lang),
    PieceActivity(:final piece) => unbroken(
      piece.entry.displayTitle(AppLocalizations.of(context)),
    ),
  };
}

/// [SessionPanel], celebrating the goal of the day once: the first time it is on
/// screen after the last activity.
///
/// Drawings: `Refonte-seance-faite-mouvement-*`.
class CelebratedSessionPanel extends ConsumerStatefulWidget {
  const CelebratedSessionPanel({
    super.key,
    required this.session,
    required this.rankOf,
    required this.onOpen,
  });

  final DailySession session;
  final LessonRank Function(CourseListing lesson) rankOf;
  final ValueChanged<SessionActivity> onOpen;

  @override
  ConsumerState<CelebratedSessionPanel> createState() =>
      _CelebratedSessionPanelState();
}

class _CelebratedSessionPanelState extends ConsumerState<CelebratedSessionPanel>
    with SingleTickerProviderStateMixin {
  /// The lesson that covers the path takes that long to go.
  static const _uncovering = 300;

  late final _time = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: _uncovering + 1500),
  );

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  void _celebrate() {
    if (!mounted || !ref.read(dayGoalCueProvider)) return;
    ref.read(dayGoalCueProvider.notifier).shown();
    unawaited(HapticFeedback.lightImpact());
    if (!MediaQuery.disableAnimationsOf(context)) {
      unawaited(_time.forward(from: 0));
    }
  }

  @override
  Widget build(BuildContext context) {
    final waiting = ref.watch(dayGoalCueProvider);
    // Under a lesson or a piece, where nothing moves, nobody would see it.
    if (waiting && TickerMode.valuesOf(context).enabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _celebrate());
    }
    return AnimatedBuilder(
      animation: _time,
      builder: (context, _) => SessionPanel(
        session: widget.session,
        rankOf: widget.rankOf,
        onOpen: widget.onOpen,
        motion: !widget.session.isReached
            ? null
            : _time.isAnimating
            ? GoalMotion(
                _time.value * _time.duration!.inMilliseconds - _uncovering,
              )
            : waiting && !MediaQuery.disableAnimationsOf(context)
            ? const GoalMotion(0)
            : null,
      ),
    );
  }
}

/// Today's session at the foot of the path: the activity to do now on paper, and
/// the three of the day beside it (change: add-music-daily-session).
///
/// Drawings: `Refonte-seance-*`.
class SessionPanel extends StatelessWidget {
  const SessionPanel({
    super.key,
    required this.session,
    required this.rankOf,
    required this.onOpen,
    this.motion,
  });

  final DailySession session;
  final LessonRank Function(CourseListing lesson) rankOf;
  final ValueChanged<SessionActivity> onOpen;

  /// While the goal just reached is celebrated.
  final GoalMotion? motion;

  @override
  Widget build(BuildContext context) {
    final current = session.isReached ? null : session.left.firstOrNull;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: context.metrics.compact ? 12 : 20,
      children: [
        Expanded(
          child: current == null
              ? SessionDonePaper(
                  left: session.left,
                  onOpen: onOpen,
                  motion: motion,
                )
              : SessionPaper(
                  activity: current,
                  rankOf: rankOf,
                  onOpen: () => onOpen(current),
                ),
        ),
        SizedBox(
          width: context.byFormat(phone: 254, tablet: 350, desktop: 360),
          child: _Day(
            session: session,
            current: current,
            rankOf: rankOf,
            onOpen: onOpen,
            motion: motion,
          ),
        ),
      ],
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({
    required this.session,
    required this.current,
    required this.rankOf,
    required this.onOpen,
    required this.motion,
  });

  final DailySession session;
  final GoalMotion? motion;
  final SessionActivity? current;
  final LessonRank Function(CourseListing lesson) rankOf;
  final ValueChanged<SessionActivity> onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Counted once the ring is closed.
    final shown = motion?.isClosed ?? true ? session.done : session.goal - 1;
    return DayCard(
      title: l10n.sessionToday,
      done: session.done,
      goal: session.goal,
      count: l10n.sessionCount(shown, session.goal),
      goalLabel: l10n.sessionGoalChange(session.done, session.goal),
      motion: motion,
      onGoal: () => unawaited(showDayGoal(context)),
      rows: [
        for (final activity in session.activities)
          _row(context, l10n, activity),
      ],
    );
  }

  Widget _row(
    BuildContext context,
    AppLocalizations l10n,
    SessionActivity activity,
  ) {
    final title = activityTitle(context, activity);
    final (icon, kind) = switch (activity) {
      LessonActivity(:final lesson) => (
        Icons.menu_book,
        // Their ranks tell several lessons apart.
        session.activities.whereType<LessonActivity>().length > 1
            ? l10n.sessionLessonNumber(rankOf(lesson).number)
            : l10n.sessionLesson,
      ),
      PieceActivity() => (Icons.music_note, l10n.sessionPiece),
      ReviewActivity() => (Icons.replay, l10n.sessionReview),
    };
    final label = '$kind, $title';
    return DayActivityRow(
      key: Key('session-${activity.id}'),
      icon: icon,
      kind: kind,
      title: title,
      shortTitle: activity is ReviewActivity
          ? l10n.sessionReviewOf(title)
          : title,
      label: activity.done ? l10n.sessionActivityDone(label) : label,
      done: activity.done,
      current: activity == current,
      onPressed: () => onOpen(activity),
    );
  }
}

/// Asks how many activities make a day.
///
/// Drawings: `Refonte-seance-objectif-*`.
Future<void> showDayGoal(BuildContext context) =>
    showCymbraDialog<void>(context, builder: (_) => const _DayGoalWindow());

class _DayGoalWindow extends ConsumerWidget {
  const _DayGoalWindow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final goal = ref.watch(todayLedgerProvider.select((s) => s.activities));
    return PickWindow(
      title: l10n.sessionGoalTitle,
      text: l10n.sessionGoalText,
      choices: [
        for (var count = leastGoal; count <= mostGoal; count++)
          PickRow(
            key: Key('session-goal-$count'),
            title: l10n.sessionGoalCount(count),
            text: switch (count) {
              1 => l10n.sessionGoalLight,
              2 => l10n.sessionGoalSteady,
              _ => l10n.sessionGoalFast,
            },
            selected: count == goal,
            onPressed: () {
              unawaited(ref.read(todayLedgerProvider.notifier).setGoal(count));
              Navigator.of(context).pop();
            },
          ),
      ],
    );
  }
}
