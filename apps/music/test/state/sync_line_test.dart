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
import 'package:music/services/course_catalog_service.dart';
import 'package:music/services/daily_session_service.dart';
import 'package:music/services/music_data_service.dart';
import 'package:music/services/play_sync_service.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/state/course_completion_notifier.dart';
import 'package:music/state/places_unsent.dart';
import 'package:music/state/play_outbox_store.dart';
import 'package:music/state/play_session_envelope.dart';
import 'package:music/state/play_sync_notifier.dart';
import 'package:music/state/session_notifier.dart';
import 'package:music/state/sync_line.dart';
import 'package:music/state/sync_retry.dart';
import 'package:music/state/today_ledger.dart';

import '../support/course_progress_fake.dart';
import '../support/daily_session_fakes.dart';
import '../support/music_data_fakes.dart';
import '../support/prefs_fakes.dart';
import '../support/retry_fakes.dart';

/// A network turned on and off by hand.
class _Network extends SteadyNetwork {
  _Network({required this.online});
  bool online;
  final _changes = StreamController<bool>.broadcast();

  void turn({required bool on}) => _changes.add(online = on);

  @override
  Future<bool> isOnline() async => online;
  @override
  Future<bool> isDefinitelyOffline() async => !online;
  @override
  Stream<bool> get onlineStatus => _changes.stream;
}

PlaySessionEnvelope _play(String id, String userId) => PlaySessionEnvelope(
  sessionId: id,
  userId: userId,
  scoreId: 'p',
  playedAtMs: 1,
  tzOffsetMinutes: 0,
  overallSyncPct: 0,
  sessionResultJson: '',
  isPractice: true,
);

class _Device {
  _Device({String? userId = 'u1', bool online = true, this.signedOnline = true})
    : network = _Network(online: online) {
    container = ProviderContainer(
      overrides: [
        preferencesServiceProvider.overrideWithValue(prefs),
        courseProgressServiceProvider.overrideWithValue(lessons),
        dailySessionServiceProvider.overrideWithValue(days),
        playSyncServiceProvider.overrideWithValue(NothingPlayed()),
        musicDataServiceProvider.overrideWithValue(FakeMusicDataService()),
        connectivityServiceProvider.overrideWithValue(network),
        currentUserIdProvider.overrideWithValue(userId),
        // Nothing leaves by itself: only the line sends it.
        canUseOnlineServicesProvider.overrideWithValue(signedOnline),
        retrySchedulerFactoryProvider.overrideWithValue(HandRetryScheduler.new),
        playRetrySchedulerProvider.overrideWithValue(HandRetryScheduler()),
      ],
    );
    addTearDown(container.dispose);
  }

  final bool signedOnline;
  final prefs = FakePreferencesService();
  final lessons = FakeCourseProgress();
  final days = FakeDailySessionServer();
  final _Network network;
  late final ProviderContainer container;

  SyncLineState get line => container.read(syncLineProvider);
  int get unsent => container.read(unsentCountProvider);

  Future<void> send() => container.read(syncLineProvider.notifier).sendNow();
  Future<void> finish(String lesson) =>
      container.read(courseCompletionProvider.notifier).markCompleted(lesson);

  void open() {
    container.listen(unsentCountProvider, (_, _) {});
    container.listen(syncLineProvider, (_, _) {});
  }
}

void main() {
  testWidgets('counts what the server lacks, of this player alone', (t) async {
    final device = _Device(signedOnline: false)
      ..lessons.error = 'offline'
      ..days.error = 'offline';
    await device.prefs.setString(placesUnsentKey('u1'), '1');
    final plays = device.container.read(playOutboxStoreProvider);
    await plays.add(_play('mine', 'u1'));
    await plays.add(_play('theirs', 'u2'));
    device.open();
    await t.pump();
    expect(device.unsent, 2, reason: 'a play, and the pieces');
    await device.finish('l1');
    await device.container.read(todayLedgerProvider.notifier).markLesson('l1');
    await t.pump();
    expect(device.unsent, 4);
    await t.pump(const Duration(seconds: 4));
  });

  testWidgets('a guest has nothing to send', (t) async {
    final device = _Device(userId: null);
    device.open();
    await device.finish('l1');
    await t.pump(const Duration(seconds: 5));
    expect(device.line.phase, SyncPhase.hidden);
  });

  testWidgets('a lesson not sent is still known after a restart', (t) async {
    final device = _Device()..lessons.error = 'offline';
    await device.prefs.setString(CourseCompletion.prefsKey, '["l1"]');
    await device.prefs.setString(CourseCompletion.unsentKey, '["l1"]');
    device.open();
    await t.pump();
    expect(device.unsent, 1);
    await t.pump(const Duration(seconds: 4));
  });

  testWidgets('shows after a few seconds, not after each play', (t) async {
    final device = _Device()..lessons.error = 'no answer';
    device.open();
    await t.pump();
    await device.finish('l1');
    await t.pump(const Duration(seconds: 2));
    expect(device.line.phase, SyncPhase.hidden);
    await t.pump(const Duration(seconds: 2));
    expect(device.line, (phase: SyncPhase.waiting, count: 1));
  });

  testWidgets('sends once however often it is asked, then goes away', (
    t,
  ) async {
    final device = _Device()..lessons.error = 'no answer';
    device.open();
    await t.pump();
    await device.finish('l1');
    await t.pump(const Duration(seconds: 4));
    device.lessons.error = null;
    for (var i = 0; i < 10; i++) {
      unawaited(device.send());
    }
    expect(device.line.phase, SyncPhase.sending);
    await t.pump(const Duration(seconds: 1));
    expect(device.lessons.recorded, ['l1']);
    expect(device.line, (phase: SyncPhase.done, count: 0));
    await t.pump(const Duration(seconds: 3));
    expect(device.line.phase, SyncPhase.hidden);
  });

  testWidgets('says when the server did not answer, and can be asked again', (
    t,
  ) async {
    final device = _Device()..lessons.error = 'no answer';
    device.open();
    await t.pump();
    await device.finish('l1');
    await t.pump(const Duration(seconds: 4));
    unawaited(device.send());
    await t.pump(const Duration(seconds: 1));
    expect(device.line, (phase: SyncPhase.failed, count: 1));
    device.lessons.error = null;
    unawaited(device.send());
    await t.pump(const Duration(seconds: 1));
    expect(device.line.phase, SyncPhase.done);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('waits for the network, then can be sent', (t) async {
    final device = _Device(online: false)..lessons.error = 'offline';
    device.open();
    await t.pump();
    await device.finish('l1');
    await t.pump(const Duration(seconds: 4));
    expect(device.line, (phase: SyncPhase.offline, count: 1));
    await device.send();
    expect(device.line.phase, SyncPhase.offline, reason: 'nothing is tried');
    device.network.turn(on: true);
    await t.pump();
    expect(device.line.phase, SyncPhase.waiting);
  });

  testWidgets('sent by itself meanwhile, it says so', (t) async {
    final device = _Device()..lessons.error = 'no answer';
    device.open();
    await t.pump();
    await device.finish('l1');
    await t.pump(const Duration(seconds: 4));
    device.lessons.error = null;
    await device.container.read(courseCompletionProvider.notifier).syncNow();
    await t.pump();
    expect(device.line.phase, SyncPhase.done);
    await t.pump(const Duration(seconds: 3));
    expect(device.line.phase, SyncPhase.hidden);
  });
}
