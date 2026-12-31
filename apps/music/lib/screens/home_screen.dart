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

import '../courses/course_manifest.dart';
import '../l10n/gen/app_localizations.dart';
import '../services/connectivity_service.dart';
import '../state/app_area.dart';
import '../state/daily_session.dart';
import '../state/day_goal_cue.dart';
import '../state/help_questions.dart';
import '../state/home_pieces.dart';
import '../state/instrument_context.dart';
import '../state/midi_status_notifier.dart';
import '../state/player_data.dart';
import '../state/player_notifier.dart';
import '../state/practice_places.dart';
import '../state/recent_pieces.dart';
import '../state/score_catalog.dart';
import '../state/session_notifier.dart';
import '../state/streak_notifier.dart';
import '../theme/redesign_theme.dart';
import '../widgets/instrument_context_widgets.dart';
import '../widgets/library_listeners.dart';
import '../widgets/run_part_name.dart';
import '../widgets/session_panel.dart';
import '../widgets/streak_listener.dart';
import '../widgets/streak_sheet.dart';
import 'drum_calibration_screen.dart';
import 'help_screen.dart';
import 'home_view.dart';
import 'lesson_player_screen.dart';
import 'my_scores_screen.dart';
import 'onboarding/sign_in_invitation.dart';
import 'open_activity.dart';
import 'open_area.dart';
import 'open_score.dart';
import 'settings_screen.dart';
import 'swap_window.dart';

/// The Play area: the pieces in progress, and those to replay completed with
/// included ones (change: add-music-practice-places).
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) => const LibraryListeners(
    child: InstrumentChoiceListener(
      child: RedesignTheme(child: Scaffold(body: _Home())),
    ),
  );
}

/// The piece the home puts forward: the latest in progress, else the latest
/// played, else the first to discover.
void _playSomething(BuildContext context, WidgetRef ref) {
  if (ref.read(recentPiecesProvider).isLoading) return;
  final played = ref.read(recentPiecesOfInstrumentProvider).valueOrNull;
  final latest =
      (played?.where((p) => p.holdsPlace).firstOrNull ?? played?.firstOrNull)
          ?.entry;
  final entry =
      latest ?? ref.read(piecesToDiscoverProvider).valueOrNull?.firstOrNull;
  if (entry != null) _open(context, ref, entry);
}

void _open(BuildContext context, WidgetRef ref, CatalogEntry entry) =>
    unawaited(
      openScore(
        context,
        ref,
        entry,
        onBrowse: ({required mine}) =>
            browseCatalogue(context, ref, mine: mine),
      ),
    );

class _Home extends ConsumerWidget {
  const _Home();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final played = ref.watch(recentPiecesOfInstrumentProvider).valueOrNull;
    final toDiscover = ref.watch(piecesToDiscoverProvider).valueOrNull;
    // Read from the device in a few milliseconds, or from the server in two
    // seconds at most when the device knows no piece of the account. Until then,
    // neither a welcome nor the pieces of a former account.
    if (played == null ||
        toDiscover == null ||
        ref.watch(recentPiecesProvider).isLoading) {
      return HomeWaitingView(player: _player(context, ref, streak: null));
    }

    final offline = !(ref.watch(isOnlineNowProvider).valueOrNull ?? true);
    final unreachable =
        ref.watch(unreachablePiecesProvider).valueOrNull ?? const <String>{};
    final drums =
        ref.watch(effectiveInstrumentContextProvider) == AppInstrument.drums;

    HomeNotes notes(CatalogEntry entry) => HomeNotes(
      opening: entry.openingNotes,
      drums: drums,
      timeSignature: entry.timeSig,
    );
    final steps = ref.watch(practiceStepsProvider);
    final latestPlayed = played.firstOrNull;
    HomePiece piece(PlayedPiece played) {
      final entry = played.entry;
      final part = switch (played.partBest) {
        final best? when played.holdsPlace && isFreed(best.score, steps) =>
          best,
        _ => null,
      };
      return HomePiece(
        title: entry.displayTitle(l10n),
        composer: entry.displayComposer(l10n),
        score: played.best?.round(),
        part: part == null
            ? null
            : HomePart(
                name: runPartName(l10n, part.part),
                score: shownScore(part.score),
                mark: switch (part.part.hand) {
                  'left' => HomePartMark.leftHand,
                  null => HomePartMark.kit,
                  _ => HomePartMark.rightHand,
                },
              ),
        standing: switch (groupOf(played, steps)) {
          PieceGroup.mastered => HomeStanding.mastered,
          PieceGroup.toPolish
              when played == latestPlayed && played.justFreed(steps) =>
            HomeStanding.justFreed,
          PieceGroup.toPolish => HomeStanding.toPolish,
          _ => null,
        },
        onSwap: played.holdsPlace
            ? () => unawaited(showSwapFromHome(context, ref, played))
            : null,
        onPlay: unreachable.contains(entry.id)
            ? null
            : () {
                // Its button says it: the whole piece, not the hand of last time.
                if (part?.part.hand != null) {
                  ref.read(playerProvider.notifier).setSelectedHands(Hand.both);
                }
                _open(context, ref, entry);
              },
        notes: notes(entry),
      );
    }

    HomeSuggestion suggestion(CatalogEntry entry) => HomeSuggestion(
      title: entry.displayTitle(l10n),
      level: entry.level.localizedLabel(l10n),
      onPlay: () => _open(context, ref, entry),
      notes: notes(entry),
    );
    bool isHere(PlayedPiece piece) => !unreachable.contains(piece.entry.id);
    final places = [
      for (final p in played)
        if (p.holdsPlace) p,
    ];
    final finished = [
      for (final p in played)
        if (p.mastered || isFreed(p.best, steps)) p,
    ];
    // The places and the row under them.
    final shown = [...places, ...finished.take(3)];
    final noneHere = shown.isNotEmpty && !shown.any(isHere);
    return HomeView(
      steps: steps,
      places: [for (final p in places) piece(p)],
      replay: [
        ...(noneHere ? played.where(isHere) : finished).map(piece),
        ...toDiscover.map(suggestion),
      ].take(3).toList(growable: false),
      firstDay: played.isEmpty,
      noneHere: noneHere,
      reminder: StreakReminder(onPlay: () => _playSomething(context, ref)),
      side: drums
          ? _kit(context, ref)
          : _path(context, ref, firstDay: played.isEmpty),
      playedDays: ref.watch(playedDaysOfWeekProvider),
      player: _player(
        context,
        ref,
        streak: ref.watch(streakProvider).valueOrNull?.current ?? 0,
      ),
      onChoose: () => unawaited(goToArea(context, ref, AppArea.catalogue)),
      onScores: () => openMyScores(context),
      offline: offline,
    );
  }

  /// [streak] is null while it is not known.
  HomePlayer _player(
    BuildContext context,
    WidgetRef ref, {
    required int? streak,
  }) {
    void settings() => openSettings(context);
    return ref.watch(canUseOnlineServicesProvider)
        ? HomeMember(
            streak: streak,
            onStreak: () => unawaited(showStreakSheet(context)),
            onProfile: () => unawaited(goToArea(context, ref, AppArea.profile)),
            onSettings: settings,
          )
        : HomeGuest(
            // Back on the home once signed in.
            onSignIn: () => unawaited(
              inviteSignIn(context, ref, SignInBenefit.keepProgress),
            ),
            onSettings: settings,
          );
  }

  HomeKit _kit(BuildContext context, WidgetRef ref) {
    final connected = ref.watch(
      midiStatusProvider.select((status) => status.connected != null),
    );
    return HomeKit(
      connected: connected,
      onOpen: connected
          ? () => unawaited(openDrumCalibration(context))
          : () => openHelp(context, question: HelpQuestion.device),
    );
  }

  /// [firstDay] is before any piece: the first lesson comes on its own then.
  HomeSide? _path(
    BuildContext context,
    WidgetRef ref, {
    required bool firstDay,
  }) {
    final next = ref.watch(nextLessonProvider);
    if (next == null) return null;
    void path() => unawaited(goToArea(context, ref, AppArea.path));
    if (firstDay && next.step == PathStep.first) {
      return HomeLesson(
        title: resolveInline(
          next.lesson.title,
          Localizations.localeOf(context).languageCode,
        ),
        done: next.done,
        total: next.total,
        onContinue: () => openLessonPlayer(context, next.lesson.id),
      );
    }
    final session = ref.watch(dailySessionProvider);
    // Listens from here too: the last activity may be opened from the home.
    ref.watch(dayGoalCueProvider);
    if (session != null) {
      final activity = session.isReached ? null : session.left.firstOrNull;
      return HomeSession(
        title: activity == null ? null : activityTitle(context, activity),
        done: session.done,
        goal: session.goal,
        onContinue: activity == null
            ? path
            : () => openActivity(context, ref, activity),
      );
    }
    // Not known yet: the card does not change under the eyes.
    if (next.step != PathStep.finished ||
        ref.watch(reviewsOfSessionProvider).isLoading) {
      return null;
    }
    return HomeLesson(
      title: AppLocalizations.of(context).homePathFinished,
      finished: true,
      done: next.done,
      total: next.total,
      onContinue: path,
    );
  }
}
