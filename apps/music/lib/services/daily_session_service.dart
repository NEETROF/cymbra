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

import 'package:fixnum/fixnum.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:grpc/grpc.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../src/grpc/daily_session.pbgrpc.dart' as daily;
import '../state/daily_session_core.dart';
import 'grpc_client.dart';
import 'rpc_deadlines.dart';

part 'daily_session_service.g.dart';

/// Today's session on every device of the account (change:
/// add-music-daily-session): what was done, and how many activities make a day.
abstract class DailySessionService {
  /// Most activities one call may send.
  static const int mostAtOnce = 100;

  /// Sends [done], [goal] and [placement], and returns what the server knows of [day]. Safe
  /// to repeat. Throws when the server did not answer.
  Future<DayRecord> syncDay({
    required String day,
    required List<DoneActivity> done,
    GoalChoice? goal,
    PathPlacement? placement,
  });
}

class GrpcDailySessionService implements DailySessionService {
  GrpcDailySessionService({
    required ClientChannel channel,
    required AuthedRunner authed,
    RpcDeadlines deadlines = const RpcDeadlines(),
  }) : _client = daily.DailySessionServiceClient(
         channel,
         interceptors: [deadlines],
       ),
       _authed = authed;

  final daily.DailySessionServiceClient _client;
  final AuthedRunner _authed;

  @override
  Future<DayRecord> syncDay({
    required String day,
    required List<DoneActivity> done,
    GoalChoice? goal,
    PathPlacement? placement,
  }) => _authed((bearer) async {
    final answer = await _client.syncDay(
      daily.SyncDayRequest(
        localDay: day,
        done: done.map(_toProto),
        goal: goal == null
            ? null
            : daily.DailyGoal(
                activities: goal.activities,
                changedAtMs: Int64(goal.changedAt),
              ),
        placement: placement == null
            ? null
            : daily.PathPlacement(
                lessonId: placement.lessonId,
                placedAtMs: Int64(placement.placedAt),
              ),
      ),
      options: bearerOptions(bearer),
    );
    return (
      done: [for (final a in answer.done) ?_fromProto(a)],
      goal: answer.hasGoal()
          ? (
              activities: answer.goal.activities,
              changedAt: answer.goal.changedAtMs.toInt(),
            )
          : null,
      placement: answer.hasPlacement()
          ? (
              lessonId: answer.placement.lessonId,
              placedAt: answer.placement.placedAtMs.toInt(),
            )
          : null,
    );
  });

  static const _kinds = {
    ActivityKind.lesson: daily.ActivityKind.ACTIVITY_KIND_LESSON,
    ActivityKind.piece: daily.ActivityKind.ACTIVITY_KIND_PIECE,
    ActivityKind.review: daily.ActivityKind.ACTIVITY_KIND_REVIEW,
  };

  static daily.DoneActivity _toProto(DoneActivity a) => daily.DoneActivity(
    kind: _kinds[a.kind],
    itemId: a.id,
    localDay: a.day,
    doneAtMs: Int64(a.at),
  );

  /// Null for a kind of a later version.
  static DoneActivity? _fromProto(daily.DoneActivity a) {
    for (final MapEntry(:key, :value) in _kinds.entries) {
      if (value == a.kind) {
        return (
          kind: key,
          id: a.itemId,
          day: a.localDay,
          at: a.doneAtMs.toInt(),
        );
      }
    }
    return null;
  }
}

@Riverpod(keepAlive: true)
DailySessionService dailySessionService(Ref ref) => GrpcDailySessionService(
  channel: ref.watch(cymbraChannelProvider),
  authed: ref.watch(authedRunnerProvider),
  deadlines: ref.watch(rpcDeadlinesProvider),
);
