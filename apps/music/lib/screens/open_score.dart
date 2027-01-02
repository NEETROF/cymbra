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

import '../l10n/gen/app_localizations.dart';
import '../state/lesson_context.dart';
import '../state/notation_data.dart';
import '../state/score_catalog.dart';
import '../state/score_preview_playback.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/catalog_unlock_sheet.dart';
import '../widgets/score_refusal_window.dart';
import 'piece_screen.dart';
import 'score_load_message.dart';
import 'swap_window.dart';

/// Opens [entry]: its sheet on the way, then the player, in one screen
/// ([PieceScreen]). A piece that cannot be opened brings the user back with a
/// localized message; one that only needs the network says so in place.
///
/// A piece that is gone, or refused because too many were opened, is said in a
/// window; [onBrowse] is what its main button does, to find another piece.
///
/// With three pieces in progress, a new one first asks which of them leaves:
/// nothing opens when the player keeps them.
///
/// The returned future completes when the player is **left**, so a caller that
/// has something to do afterwards (the no-account try offering sign-in) can
/// simply await it; callers that just open a score keep ignoring it.
Future<void> openScore(
  BuildContext context,
  WidgetRef ref,
  CatalogEntry entry, {
  void Function({required bool mine})? onBrowse,
}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  // Over the whole window, without the rail.
  final navigator = Navigator.of(context, rootNavigator: true);

  // A new piece takes a place (change: add-music-practice-places).
  if (!await askForPlace(context, ref, entry) || !context.mounted) return;

  // Opening a piece silences any teaser audition (change:
  // add-score-daily-access-rewards): the clip and the synth share the engine.
  unawaited(ref.read(scorePreviewPlaybackProvider.notifier).stop());
  ref.read(selectedScoreProvider.notifier).select(entry);

  final failure = await navigator.push<ScoreLoadFailure>(
    MaterialPageRoute(builder: (_) => PieceScreen(entry: entry)),
  );
  if (failure == null) return;
  if (failure == ScoreLoadFailure.locked) {
    // Another piece may have been chosen there, when this one needed a network.
    // Refused by the daily quota (change: add-score-daily-access-rewards): not
    // an error — offer the teaser / the points unlock.
    if (!context.mounted) return;
    final piece = ref.read(selectedScoreProvider) ?? entry;
    await showCatalogUnlockSheet(context, ref, piece);
    return;
  }
  if (context.mounted && ScoreRefusal.of(failure) != null) {
    await showScoreRefusal(context, failure, onBrowse: onBrowse);
    return;
  }
  showAppSnackBar(messenger, scoreLoadFailureMessage(l10n, failure));
}

/// How a step of a lesson could open its piece (change: add-music-piece-lessons).
enum PieceOpenOutcome {
  /// The player opened, and has been left since.
  opened,

  /// The piece could not be loaded.
  missing,

  /// The piece needs a network.
  offline,
}

/// Opens [entry] with what [lesson] decides for that run. A lesson takes no place
/// and asks nothing. Completes when the player is left, or could not open.
Future<PieceOpenOutcome> openScoreForLesson(
  BuildContext context,
  WidgetRef ref,
  CatalogEntry entry, {
  required LessonContext lesson,
}) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  final pending = ref.read(pendingLessonContextProvider.notifier);
  unawaited(ref.read(scorePreviewPlaybackProvider.notifier).stop());
  pending.arm(lesson);
  ref.read(selectedScoreProvider.notifier).select(entry);
  try {
    final failure = await navigator.push<ScoreLoadFailure>(
      MaterialPageRoute(
        builder: (_) => PieceScreen(entry: entry, inLesson: true),
      ),
    );
    return switch (failure) {
      null => PieceOpenOutcome.opened,
      ScoreLoadFailure.offlineUnavailable => PieceOpenOutcome.offline,
      _ => PieceOpenOutcome.missing,
    };
  } finally {
    pending.clear();
  }
}
