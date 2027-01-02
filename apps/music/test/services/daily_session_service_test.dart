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
import 'package:flutter_test/flutter_test.dart';
import 'package:grpc/grpc.dart';
import 'package:mockito/annotations.dart';
import 'package:music/services/daily_session_service.dart';
import 'package:music/services/grpc_client.dart';
import 'package:music/services/token_refresher.dart';
import 'package:music/src/grpc/daily_session.pbgrpc.dart' as daily;
import 'package:music/state/daily_session_core.dart';

import '../support/auth_fakes.dart';
@GenerateNiceMocks([MockSpec<TokenRefresher>()])
import 'daily_session_service_test.mocks.dart';

class _Server extends daily.DailySessionServiceBase {
  _Server(this.answer);
  final daily.SyncDayResponse Function() answer;
  final List<daily.SyncDayRequest> requests = [];

  @override
  Future<daily.SyncDayResponse> syncDay(
    ServiceCall call,
    daily.SyncDayRequest request,
  ) async {
    requests.add(request);
    return answer();
  }
}

void main() {
  Future<GrpcDailySessionService> service(_Server implementation) async {
    final server = Server.create(services: [implementation]);
    await server.serve(address: 'localhost', port: 0);
    final channel = ClientChannel(
      'localhost',
      port: server.port!,
      options: const ChannelOptions(credentials: ChannelCredentials.insecure()),
    );
    addTearDown(() async {
      await channel.shutdown();
      await server.shutdown();
    });
    return GrpcDailySessionService(
      channel: channel,
      authed: AuthedRunner(
        tokenStore: FakeTokenStore(),
        refresher: MockTokenRefresher(),
      ),
    );
  }

  test('sends what was done and the goal, and reads the day back', () async {
    final server = _Server(
      () => daily.SyncDayResponse(
        done: [
          daily.DoneActivity(
            kind: daily.ActivityKind.ACTIVITY_KIND_PIECE,
            itemId: 'p1',
            localDay: '2026-12-30',
            doneAtMs: Int64(1200),
          ),
          // Of a later version of the server: left out.
          daily.DoneActivity(itemId: 'x', localDay: '2026-12-30'),
        ],
        goal: daily.DailyGoal(activities: 3, changedAtMs: Int64(900)),
        placement: daily.PathPlacement(lessonId: 'l8', placedAtMs: Int64(950)),
      ),
    );
    final s = await service(server);
    final day = await s.syncDay(
      day: '2026-12-30',
      done: const [
        (kind: ActivityKind.lesson, id: 'l1', day: '2026-12-29', at: 500),
        (kind: ActivityKind.review, id: 'l0', day: '2026-12-30', at: 700),
      ],
      goal: (activities: 1, changedAt: 800),
      placement: (lessonId: 'l3', placedAt: 850),
    );
    final sent = server.requests.single;
    expect(sent.localDay, '2026-12-30');
    expect(
      [for (final a in sent.done) (a.kind, a.itemId, a.localDay, a.doneAtMs)],
      [
        (
          daily.ActivityKind.ACTIVITY_KIND_LESSON,
          'l1',
          '2026-12-29',
          Int64(500),
        ),
        (
          daily.ActivityKind.ACTIVITY_KIND_REVIEW,
          'l0',
          '2026-12-30',
          Int64(700),
        ),
      ],
    );
    expect((sent.goal.activities, sent.goal.changedAtMs), (1, Int64(800)));
    expect(day.done, [
      (kind: ActivityKind.piece, id: 'p1', day: '2026-12-30', at: 1200),
    ]);
    expect(day.goal, (activities: 3, changedAt: 900));
    expect(
      (sent.placement.lessonId, sent.placement.placedAtMs),
      ('l3', Int64(850)),
    );
    expect(day.placement, (lessonId: 'l8', placedAt: 950));
  });

  test('a goal never chosen is absent both ways', () async {
    final server = _Server(daily.SyncDayResponse.new);
    final day = await (await service(
      server,
    )).syncDay(day: '2026-12-30', done: const []);
    expect(server.requests.single.hasGoal(), isFalse);
    expect(server.requests.single.hasPlacement(), isFalse);
    expect(day.placement, isNull);
    expect(day.done, isEmpty);
    expect(day.goal, isNull);
  });

  test('a server without the call is not an empty day', () async {
    final s = await service(
      _Server(() => throw const GrpcError.unimplemented()),
    );
    await expectLater(
      s.syncDay(day: '2026-12-30', done: const []),
      throwsA(anything),
    );
  });
}
