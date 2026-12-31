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

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/daily_session.dart';
import '../state/performance_scoring.dart';
import '../state/practice_places.dart';
import '../state/player_notifier.dart';
import '../state/recent_pieces.dart';
import '../state/score_catalog.dart';
import '../state/today_ledger.dart';

/// Placed over the player: keeps the list of played pieces up to date (change:
/// restyle-music-app). A piece counts as played once it starts, so a run left
/// before the end counts too.
class PlayedPieceListener extends ConsumerWidget {
  const PlayedPieceListener({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(playerProvider.select((d) => d.isPlaying), (_, playing) {
      final entry = ref.read(selectedScoreProvider);
      if (!playing || entry == null) return;
      unawaited(
        ref
            .read(recentPiecesProvider.notifier)
            .markPlayed(
              entry,
              isPercussion: ref.read(playerProvider).isPercussion,
            ),
      );
    });
    ref.listen(performanceScorerProvider.select((s) => s.lastResult), (
      former,
      result,
    ) {
      final entry = ref.read(selectedScoreProvider);
      if (result == null || identical(result, former) || entry == null) return;
      final player = ref.read(playerProvider);
      // Before the run is recorded: it may free the place.
      final held = ref
          .read(piecesOfSessionProvider)
          .where((piece) => piece.isAnyOf({entry.id}))
          .firstOrNull;
      if (held != null) {
        unawaited(
          ref
              .read(todayLedgerProvider.notifier)
              .markPiece(sessionPieceId(held.entry)),
        );
      }
      unawaited(
        ref
            .read(recentPiecesProvider.notifier)
            .recordRun(
              entry,
              isPercussion: player.isPercussion,
              run: runCountOf(result, player),
            ),
      );
    });
    return child;
  }
}
