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
class PlayedPieceListener extends ConsumerStatefulWidget {
  const PlayedPieceListener({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<PlayedPieceListener> createState() =>
      _PlayedPieceListenerState();
}

class _PlayedPieceListenerState extends ConsumerState<PlayedPieceListener> {
  /// How often the time played is added to today's session (change:
  /// add-music-daily-session).
  static const _step = Duration(seconds: 5);
  Timer? _practice;

  /// Every start counts from zero: less than a step is not kept.
  void _countPractice(bool playing) {
    _practice?.cancel();
    _practice = !playing
        ? null
        : Timer.periodic(_step, (_) {
            final held = _held();
            if (held == null) return;
            unawaited(
              ref
                  .read(todayLedgerProvider.notifier)
                  .practise(sessionPieceId(held.entry), _step),
            );
          });
  }

  /// The piece played, when it is one of those in progress.
  PlayedPiece? _held() {
    final entry = ref.read(selectedScoreProvider);
    if (entry == null) return null;
    return ref
        .read(piecesOfSessionProvider)
        .where((piece) => piece.isAnyOf({entry.id}))
        .firstOrNull;
  }

  @override
  void dispose() {
    _practice?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(playerProvider.select((d) => d.isPlaying), (_, playing) {
      _countPractice(playing);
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
      if (_held() case final held?) {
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
    return widget.child;
  }
}
