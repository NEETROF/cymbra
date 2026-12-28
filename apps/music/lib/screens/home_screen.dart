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
import '../state/catalog_search_notifier.dart';
import '../state/help_questions.dart';
import '../state/home_pieces.dart';
import '../state/instrument_context.dart';
import '../state/midi_status_notifier.dart';
import '../state/recent_pieces.dart';
import '../state/score_catalog.dart';
import '../state/session_notifier.dart';
import '../state/streak_notifier.dart';
import '../theme/redesign_theme.dart';
import '../widgets/instrument_context_widgets.dart';
import '../widgets/library_listeners.dart';
import '../widgets/streak_sheet.dart';
import 'drum_calibration_screen.dart';
import 'help_screen.dart';
import 'home_view.dart';
import 'lesson_player_screen.dart';
import 'onboarding/sign_in_invitation.dart';
import 'open_area.dart';
import 'open_score.dart';
import 'settings_screen.dart';

/// The Play area until the places ship (change: restyle-music-app): the pieces
/// played on this device, completed with included ones.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => LibraryListeners(
    onPlay: () => _playSomething(context, ref),
    child: const InstrumentChoiceListener(
      child: RedesignTheme(child: Scaffold(body: _Home())),
    ),
  );

  /// The piece the home puts forward: the latest one, or the first to discover.
  void _playSomething(BuildContext context, WidgetRef ref) {
    if (ref.read(recentPiecesProvider).isLoading) return;
    final latest = ref
        .read(recentPiecesOfInstrumentProvider)
        .valueOrNull
        ?.firstOrNull
        ?.entry;
    final entry =
        latest ?? ref.read(piecesToDiscoverProvider).valueOrNull?.firstOrNull;
    if (entry != null) _open(context, ref, entry);
  }
}

void _open(BuildContext context, WidgetRef ref, CatalogEntry entry) =>
    unawaited(
      openScore(
        context,
        ref,
        entry,
        onBrowse: ({required mine}) => _browse(context, ref, mine: mine),
      ),
    );

/// Leads to the catalogue, or to the player's own scores in it.
void _browse(BuildContext context, WidgetRef ref, {required bool mine}) {
  if (ref.read(canUseOnlineServicesProvider)) {
    // Held until the catalogue is on screen and listens to it.
    final search = ref.listenManual(catalogSearchProvider, (_, _) {});
    ref.read(catalogSearchProvider.notifier).setMyScoresOnly(mine);
    WidgetsBinding.instance.addPostFrameCallback((_) => search.close());
  }
  unawaited(goToArea(context, ref, AppArea.catalogue));
}

class _Home extends ConsumerWidget {
  const _Home();

  /// From how many played pieces the full home shows.
  static const _full = 5;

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
    HomePiece piece(PlayedPiece played) => HomePiece(
      title: played.entry.displayTitle(l10n),
      composer: played.entry.displayComposer(l10n),
      score: played.best?.round(),
      onPlay: unreachable.contains(played.entry.id)
          ? null
          : () => _open(context, ref, played.entry),
      notes: notes(played.entry),
    );
    HomeSuggestion suggestion(CatalogEntry entry) => HomeSuggestion(
      title: entry.displayTitle(l10n),
      level: entry.level.localizedLabel(l10n),
      onPlay: () => _open(context, ref, entry),
      notes: notes(entry),
    );
    // Three slots: the pieces played, then included ones.
    List<HomeTile> tiles(Iterable<PlayedPiece> pieces) => [
      ...pieces.map(piece),
      ...toDiscover.map(suggestion),
    ].take(3).toList(growable: false);

    final latest = played.isEmpty ? null : piece(played.first);
    final side = drums ? _kit(context, ref) : _lesson(context, ref);
    final days = ref.watch(playedDaysOfWeekProvider);
    final player = _player(
      context,
      ref,
      streak: ref.watch(streakProvider).valueOrNull?.current ?? 0,
    );

    if (latest != null && played.length >= _full) {
      bool isHere(PlayedPiece piece) => !unreachable.contains(piece.entry.id);
      // The big card, the two beside it and the row under them.
      final noneHere = !played.take(6).any(isHere);
      return HomeView(
        latest: latest,
        others: [for (final p in played.skip(1).take(2)) piece(p)],
        replay: tiles(noneHere ? played.where(isHere) : played.skip(3)),
        noneHere: noneHere,
        side: side,
        playedDays: days,
        player: player,
        offline: offline,
      );
    }
    return FirstPiecesView(
      latest: latest,
      pieces: tiles(played.skip(1)),
      side: side,
      playedDays: days,
      player: player,
      onChoose: () => unawaited(goToArea(context, ref, AppArea.catalogue)),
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
      pieces: ref.watch(connectedKitPiecesProvider),
      onOpen: connected
          ? () => unawaited(openDrumCalibration(context))
          : () => openHelp(context, question: HelpQuestion.device),
    );
  }

  HomeLesson? _lesson(BuildContext context, WidgetRef ref) {
    final next = ref.watch(nextLessonProvider);
    if (next == null) return null;
    final finished = next.step == PathStep.finished;
    return HomeLesson(
      title: finished
          ? AppLocalizations.of(context).homePathFinished
          : resolveInline(
              next.lesson.title,
              Localizations.localeOf(context).languageCode,
            ),
      done: next.done,
      total: next.total,
      step: next.step,
      onContinue: finished
          ? () => unawaited(goToArea(context, ref, AppArea.path))
          : () => openLessonPlayer(context, next.lesson.id),
    );
  }
}
