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

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/services/connectivity_service.dart';
import 'package:music/services/daily_session_service.dart';
import 'package:music/services/music_data_service.dart';
import 'package:music/services/music_local_data.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/state/daily_session_core.dart';
import 'package:music/state/now_provider.dart';
import 'package:music/state/session_notifier.dart';
import 'package:music/state/sync_retry.dart';
import 'package:music/state/today_ledger.dart';

import '../support/daily_session_fakes.dart';
import '../support/music_data_fakes.dart';
import '../support/prefs_fakes.dart';
import '../support/retry_fakes.dart';

class _Network extends SteadyNetwork {
  _Network(this.back);
  final Stream<void> back;
  @override
  Stream<void> get onOnline => back;
}

class _ForgetsDays implements MusicLocalData {
  _ForgetsDays(this._prefs);
  final PreferencesService _prefs;
  @override
  Future<void> erase(String userId) => _prefs.remove(todayLedgerKey(userId));

  @override
  Future<void> eraseSent(String userId) async {}
}

class _Device {
  _Device({
    this.userId = 'u1',
    FakeDailySessionServer? server,
    FakePreferencesService? prefs,
    FakeMusicDataService? musicData,
    DateTime? now,
  }) : server = server ?? FakeDailySessionServer(),
       prefs = prefs ?? FakePreferencesService(),
       now = now ?? DateTime(2026, 12, 31, 10) {
    container = ProviderContainer(
      overrides: [
        preferencesServiceProvider.overrideWithValue(this.prefs),
        dailySessionServiceProvider.overrideWithValue(this.server),
        currentUserIdProvider.overrideWithValue(userId),
        canUseOnlineServicesProvider.overrideWithValue(userId != null),
        connectivityServiceProvider.overrideWithValue(_Network(back.stream)),
        musicDataServiceProvider.overrideWithValue(
          musicData ?? FakeMusicDataService(),
        ),
        musicLocalDataProvider.overrideWithValue(_ForgetsDays(this.prefs)),
        nowFnProvider.overrideWithValue(() => this.now),
        retrySchedulerFactoryProvider.overrideWithValue(() => retry),
      ],
    );
    addTearDown(() async {
      await pumpEventQueue();
      container.dispose();
      await back.close();
    });
    container.read(todayLedgerProvider);
  }

  final String? userId;
  final FakeDailySessionServer server;
  final FakePreferencesService prefs;
  DateTime now;
  final back = StreamController<void>.broadcast();
  final retry = HandRetryScheduler();
  late final ProviderContainer container;

  TodayLedger get ledger => container.read(todayLedgerProvider.notifier);
  TodayState get today => container.read(todayLedgerProvider);
  List<String> get done => [for (final a in today.done) a.id];
}

/// Knows nothing of where the path starts.
class _OlderServer extends FakeDailySessionServer {
  @override
  Future<DayRecord> syncDay({
    required String day,
    required List<DoneActivity> done,
    GoalChoice? goal,
    PathPlacement? placement,
  }) => super.syncDay(day: day, done: done, goal: goal);
}

void main() {
  test('two devices share the activities and the goal', () async {
    final server = FakeDailySessionServer();
    final phone = _Device(server: server);
    final tablet = _Device(server: server);
    await pumpEventQueue();
    await phone.ledger.markLesson('l1');
    await phone.ledger.setGoal(3);
    await tablet.ledger.sync();
    expect(tablet.done, ['l1']);
    expect(tablet.today.activities, 3);
  });

  test('two devices share where the path starts, the latest wins', () async {
    final server = FakeDailySessionServer();
    final phone = _Device(server: server);
    final tablet = _Device(server: server, now: DateTime(2026, 12, 31, 9));
    await pumpEventQueue();
    expect(phone.today.settled, isTrue);
    await phone.ledger.place('l8');
    await tablet.ledger.sync();
    expect(tablet.today.placement?.lessonId, 'l8');
    expect(tablet.today.placementUnsent, isFalse);
    // The clock of the tablet is late: its answer is still the latest.
    await tablet.ledger.place('l3');
    await phone.ledger.sync();
    expect(phone.today.placement?.lessonId, 'l3');
  });

  test('where the path starts waits for the network', () async {
    final prefs = FakePreferencesService();
    final server = FakeDailySessionServer()..error = Exception('offline');
    final before = _Device(prefs: prefs, server: server);
    await pumpEventQueue();
    // The question can be asked all the same.
    expect(before.today.settled, isTrue);
    await before.ledger.place('l8');

    server.error = null;
    final after = _Device(prefs: prefs, server: server);
    await pumpEventQueue();
    expect(after.today.placement?.lessonId, 'l8');
    expect(server.placement?.lessonId, 'l8');
    expect(after.today.placementUnsent, isFalse);
  });

  test('a server that does not know the answer is told again', () async {
    final device = _Device(server: _OlderServer());
    await pumpEventQueue();
    await device.ledger.place('l8');
    expect(device.today.placement?.lessonId, 'l8');
    expect(device.today.placementUnsent, isTrue);
  });

  test('waits for the network, then sends once', () async {
    final device = _Device();
    await pumpEventQueue();
    device.server.error = Exception('offline');
    await device.ledger.markPiece('p1');
    expect(device.done, ['p1']);
    expect(device.server.done, isEmpty);

    device.server.error = null;
    device.back.add(null);
    await pumpEventQueue();
    expect([for (final a in device.server.done) a.id], ['p1']);
    expect(device.today.unsent, isEmpty);
  });

  test('asks again when the network is announced before it answers', () async {
    final device = _Device();
    await pumpEventQueue();
    expect(device.retry.pending, isNull);
    device.server.error = Exception('offline');
    await device.ledger.markPiece('p1');
    device.back.add(null);
    await pumpEventQueue();
    expect(device.server.done, isEmpty);

    await device.retry.elapse();
    expect(device.server.done, isEmpty);
    device.server.error = null;
    await device.retry.elapse();
    expect([for (final a in device.server.done) a.id], ['p1']);
    expect(device.today.unsent, isEmpty);
    expect(device.retry.pending, isNull);
  });

  test('a guest has nothing to ask again', () async {
    final device = _Device(userId: null);
    await device.ledger.markPiece('p1');
    expect(device.retry.delays, isEmpty);
  });

  test('comes back after a restart, with what was not sent', () async {
    final prefs = FakePreferencesService();
    final server = FakeDailySessionServer()..error = Exception('offline');
    final before = _Device(prefs: prefs, server: server);
    await pumpEventQueue();
    await before.ledger.markReview('l1');
    await before.ledger.setGoal(1);

    server.error = null;
    final after = _Device(prefs: prefs, server: server);
    await pumpEventQueue();
    expect(after.done, ['l1']);
    expect(after.today.activities, 1);
    expect(server.done, hasLength(1));
    expect(server.goal?.activities, 1);
  });

  test('the same activity counts once', () async {
    final device = _Device();
    await pumpEventQueue();
    final calls = device.server.calls;
    await device.ledger.markPiece('p1');
    await device.ledger.markPiece('p1');
    await pumpEventQueue();
    expect(device.done, ['p1']);
    expect(device.server.calls, calls + 1);
  });

  test('a new day starts empty and keeps the goal', () async {
    final device = _Device();
    await pumpEventQueue();
    await device.ledger.markLesson('l1');
    await device.ledger.setGoal(3);
    device.now = DateTime(2027, 1, 1, 0, 1);
    device.container.read(localDayProvider.notifier).refresh();
    await pumpEventQueue();
    expect(device.done, isEmpty);
    expect(device.today.activities, 3);
  });

  test('a guest keeps the day on the device, away from the account', () async {
    final prefs = FakePreferencesService();
    final guest = _Device(userId: null, prefs: prefs);
    await pumpEventQueue();
    await guest.ledger.markLesson('l1');
    expect(guest.done, ['l1']);
    expect(guest.server.calls, 0);

    final member = _Device(prefs: prefs);
    await pumpEventQueue();
    expect(member.done, isEmpty);
  });

  test('what is from before an erasure is forgotten, not sent', () async {
    final prefs = FakePreferencesService();
    final server = FakeDailySessionServer()..error = Exception('offline');
    final before = _Device(prefs: prefs, server: server);
    await pumpEventQueue();
    await before.ledger.markLesson('old');

    server.error = null;
    final after = _Device(
      prefs: prefs,
      server: server,
      musicData: FakeMusicDataService(
        mark: DateTime(2026, 12, 31, 11).millisecondsSinceEpoch,
      ),
    );
    await pumpEventQueue();
    expect(server.done, isEmpty);
    expect(after.done, isEmpty);
  });

  test('unreadable storage starts a plain day', () async {
    final device = _Device(
      prefs: FakePreferencesService({todayLedgerKey('u1'): '{nope'}),
    );
    await pumpEventQueue();
    expect(device.today.loaded, isTrue);
    expect(device.today.activities, usualGoal);
  });

  test('a piece is done after three minutes, in several goes', () async {
    final prefs = FakePreferencesService();
    final before = _Device(prefs: prefs);
    await pumpEventQueue();
    await before.ledger.practise('p1', const Duration(seconds: 100));
    expect(before.done, isEmpty);

    // After a restart, the time played is still there.
    final device = _Device(prefs: prefs);
    await pumpEventQueue();
    expect(device.today.practiceOf('p1'), const Duration(seconds: 100));
    await device.ledger.practise('p2', const Duration(seconds: 100));
    expect(device.done, isEmpty);
    await device.ledger.practise('p1', const Duration(seconds: 80));
    expect(device.done, ['p1']);
    // Done, it is not counted any more.
    await device.ledger.practise('p1', const Duration(seconds: 80));
    expect(device.today.practiceOf('p1'), enoughPractice);
  });

  test('the time played starts again at midnight', () async {
    final prefs = FakePreferencesService();
    final device = _Device(prefs: prefs);
    await pumpEventQueue();
    await device.ledger.practise('p1', const Duration(seconds: 170));
    device.now = DateTime(2027, 1, 1, 0, 1);
    await device.ledger.practise('p1', const Duration(seconds: 20));
    expect(device.done, isEmpty);
    expect(device.today.practiceOf('p1'), const Duration(seconds: 20));

    final later = _Device(prefs: prefs, now: DateTime(2027, 1, 2));
    await pumpEventQueue();
    expect(later.today.practiceOf('p1'), Duration.zero);
  });
}
