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
import '../state/home_pieces.dart';
import '../state/instrument_context.dart';
import '../state/midi_status_notifier.dart';
import '../state/recent_pieces.dart';
import '../state/score_catalog.dart';
import '../state/session_notifier.dart';
import '../state/streak_notifier.dart';
import '../theme/redesign_theme.dart';
import '../widgets/library_listeners.dart';
import '../widgets/streak_sheet.dart';
import 'drum_calibration_screen.dart';
import 'help_screen.dart';
import 'home_view.dart';
import 'lesson_player_screen.dart';
import 'open_area.dart';
import 'open_score.dart';

/// The Play area until the places ship (change: restyle-music-app): the pieces
/// played on this device, completed with included ones.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) => const LibraryListeners(
    child: RedesignTheme(child: Scaffold(body: _Home())),
  );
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
    // Both are read from the device, in a few milliseconds.
    if (played == null || toDiscover == null) return const SizedBox.shrink();

    final offline = !(ref.watch(isOnlineNowProvider).valueOrNull ?? true);
    final unreachable =
        ref.watch(unreachablePiecesProvider).valueOrNull ?? const <String>{};
    final drums =
        ref.watch(effectiveInstrumentContextProvider) == AppInstrument.drums;
    final signedIn = ref.watch(canUseOnlineServicesProvider);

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
          : () => unawaited(openScore(context, ref, played.entry)),
      notes: notes(played.entry),
    );
    HomeSuggestion suggestion(CatalogEntry entry) => HomeSuggestion(
      title: entry.displayTitle(l10n),
      level: entry.level.localizedLabel(l10n),
      onPlay: () => unawaited(openScore(context, ref, entry)),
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
    final streak = ref.watch(streakProvider).valueOrNull?.current ?? 0;
    void onStreak() => unawaited(showStreakSheet(context));
    void onProfile() => unawaited(goToArea(context, ref, AppArea.profile));

    if (latest != null && played.length >= _full) {
      return HomeView(
        latest: latest,
        others: [for (final p in played.skip(1).take(2)) piece(p)],
        replay: tiles(played.skip(3)),
        side: side,
        playedDays: days,
        streak: streak,
        onStreak: onStreak,
        onProfile: onProfile,
        offline: offline,
      );
    }
    return FirstPiecesView(
      latest: latest,
      pieces: tiles(played.skip(1)),
      side: side,
      playedDays: days,
      streak: streak,
      onChoose: () => unawaited(goToArea(context, ref, AppArea.catalogue)),
      onStreak: onStreak,
      onProfile: onProfile,
      onSignIn: signedIn ? null : onProfile,
      offline: offline,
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
          : () => openHelp(context),
    );
  }

  HomeLesson? _lesson(BuildContext context, WidgetRef ref) {
    final next = ref.watch(nextLessonProvider);
    if (next == null) return null;
    return HomeLesson(
      title: resolveInline(
        next.lesson.title,
        Localizations.localeOf(context).languageCode,
      ),
      done: next.done,
      total: next.total,
      first: next.first,
      onContinue: () => openLessonPlayer(context, next.lesson.id),
    );
  }
}
