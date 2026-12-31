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

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:music/services/daily_session_service.dart';
import 'package:music/state/daily_session.dart';
import 'package:music/state/daily_session_core.dart';
import 'package:music/state/instrument_context.dart';
import 'package:music/state/recent_pieces.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/state/today_ledger.dart';

import 'played_samples.dart';

/// The days of one account, as the server joins them. [error] makes every call
/// fail.
class FakeDailySessionServer implements DailySessionService {
  final done = <DoneActivity>[];
  GoalChoice? goal;
  PathPlacement? placement;
  Object? error;
  int calls = 0;

  @override
  Future<DayRecord> syncDay({
    required String day,
    required List<DoneActivity> done,
    GoalChoice? goal,
    PathPlacement? placement,
  }) async {
    calls++;
    if (error case final error?) throw error;
    for (final a in done) {
      if (!this.done.any(
        (b) => b.kind == a.kind && b.id == a.id && b.day == a.day,
      )) {
        this.done.add(a);
      }
    }
    if (goal != null && goal.changedAt > (this.goal?.changedAt ?? 0)) {
      this.goal = goal;
    }
    if (placement != null &&
        placement.placedAt > (this.placement?.placedAt ?? 0)) {
      this.placement = placement;
    }
    return (
      done: [
        for (final a in this.done)
          if (a.day == day) a,
      ],
      goal: this.goal,
      placement: this.placement,
    );
  }
}

/// Makes [entry] the piece of today's session, [done] before or when the ledger says
/// so.
List<Override> pieceOfTheDay(CatalogEntry entry, {bool done = false}) {
  final piece = PlayedPiece(
    entry: entry,
    instrument: AppInstrument.keyboard,
    playedAt: DateTime(2026, 12, 30),
    holdsPlace: true,
  );
  return [
    recentPiecesProvider.overrideWith(() => SampleRecentPieces([piece])),
    dailySessionProvider.overrideWith(
      (ref) => DailySession(
        goal: 1,
        activities: [
          SessionActivity.piece(
            piece: piece,
            done:
                done ||
                ref.watch(todayLedgerProvider.select((s) => s.done.isNotEmpty)),
          ),
        ],
      ),
    ),
  ];
}
