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
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:music/services/connectivity_service.dart';
import 'package:music/services/music_data_service.dart';
import 'package:music/services/music_local_data.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/state/music_data_epoch.dart';
import 'package:music/state/music_data_erasure.dart';
import 'package:music/state/session_notifier.dart';

import '../support/prefs_fakes.dart';
@GenerateNiceMocks([
  MockSpec<MusicDataService>(),
  MockSpec<MusicLocalData>(),
  MockSpec<ConnectivityService>(),
])
import 'music_data_erasure_test.mocks.dart';

final _user = StateProvider<String?>((_) => 'u1');

void main() {
  late MockMusicDataService server;
  late MockMusicLocalData device;
  late FakePreferencesService prefs;
  late StreamController<void> online;

  setUp(() {
    server = MockMusicDataService();
    device = MockMusicLocalData();
    prefs = FakePreferencesService();
    online = StreamController<void>.broadcast();
    addTearDown(online.close);
    when(server.erasedAt()).thenAnswer((_) async => 0);
    when(server.eraseMyData()).thenAnswer((_) async => 5000);
  });

  ProviderContainer container({String? userId = 'u1'}) {
    final connectivity = MockConnectivityService();
    when(connectivity.onOnline).thenAnswer((_) => online.stream);
    final c = ProviderContainer(
      overrides: [
        musicDataServiceProvider.overrideWithValue(server),
        musicLocalDataProvider.overrideWithValue(device),
        preferencesServiceProvider.overrideWithValue(prefs),
        connectivityServiceProvider.overrideWithValue(connectivity),
        _user.overrideWith((_) => userId),
        currentUserIdProvider.overrideWith((ref) => ref.watch(_user)),
      ],
    );
    addTearDown(c.dispose);
    c.listen(musicDataErasureProvider, (_, _) {});
    return c;
  }

  MusicDataErasure notifier(ProviderContainer c) =>
      c.read(musicDataErasureProvider.notifier);
  String? mark(String userId) => prefs.store[MusicDataErasure.markKey(userId)];

  group('erase', () {
    test('the server first, then this device', () async {
      final c = container();
      await notifier(c).erase();
      verifyInOrder([server.eraseMyData(), device.erase('u1')]);
      expect(c.read(musicDataErasureProvider), MusicErasure.done);
      expect(mark('u1'), '5000');
      expect(c.read(musicDataEpochProvider), 1);
      // Up to date: no question before the next send.
      expect(await notifier(c).ensureFresh(), isTrue);
      verifyNever(server.erasedAt());
    });

    test('without an answer nothing is forgotten here', () async {
      when(server.eraseMyData()).thenThrow(Exception('offline'));
      final c = container();
      await notifier(c).erase();
      expect(c.read(musicDataErasureProvider), MusicErasure.failed);
      verifyNever(device.erase(any));
      expect(mark('u1'), isNull);
      expect(c.read(musicDataEpochProvider), 0);
    });

    test('an answer that was lost is caught up at the next contact', () async {
      when(server.eraseMyData()).thenThrow(TimeoutException('lost'));
      final c = container();
      await notifier(c).ensureFresh();
      await notifier(c).erase();
      when(server.erasedAt()).thenAnswer((_) async => 5000);
      expect(await notifier(c).ensureFresh(), isTrue);
      verify(device.erase('u1')).called(1);
    });

    test('a second tap while it runs does nothing', () async {
      final answer = Completer<int>();
      when(server.eraseMyData()).thenAnswer((_) => answer.future);
      final c = container();
      final first = notifier(c).erase();
      expect(c.read(musicDataErasureProvider), MusicErasure.running);
      await notifier(c).erase();
      answer.complete(5000);
      await first;
      verify(server.eraseMyData()).called(1);
    });

    test('a guest has nothing to erase on the server', () async {
      final c = container(userId: null);
      await notifier(c).erase();
      verifyNever(server.eraseMyData());
      expect(c.read(musicDataErasureProvider), MusicErasure.idle);
    });
  });

  group('contact with the server', () {
    test('an erasure from another device empties this one, once', () async {
      when(server.erasedAt()).thenAnswer((_) async => 7000);
      final c = container();
      expect(await notifier(c).ensureFresh(), isTrue);
      expect(await notifier(c).refresh(), isTrue);
      verify(device.erase('u1')).called(1);
      expect(mark('u1'), '7000');
      expect(c.read(musicDataEpochProvider), 1);
      // The player asked for it elsewhere: no message here.
      expect(c.read(musicDataErasureProvider), MusicErasure.idle);
    });

    test('an erasure already applied changes nothing', () async {
      prefs.store[MusicDataErasure.markKey('u1')] = '7000';
      when(server.erasedAt()).thenAnswer((_) async => 7000);
      final c = container();
      expect(await notifier(c).ensureFresh(), isTrue);
      verifyNever(device.erase(any));
    });

    test('no answer: nothing may be sent, nothing is emptied', () async {
      when(server.erasedAt()).thenThrow(Exception('offline'));
      final c = container();
      expect(await notifier(c).ensureFresh(), isFalse);
      verifyNever(device.erase(any));
    });

    test('several askers share one question', () async {
      final answer = Completer<int>();
      when(server.erasedAt()).thenAnswer((_) => answer.future);
      final c = container();
      final all = [for (var i = 0; i < 3; i++) notifier(c).ensureFresh()];
      answer.complete(0);
      expect(await Future.wait(all), [true, true, true]);
      verify(server.erasedAt()).called(1);
    });

    test('a guest sends nothing', () async {
      final c = container(userId: null);
      expect(await notifier(c).ensureFresh(), isFalse);
      verifyNever(server.erasedAt());
    });

    test('a sign-in and a return of the network ask again', () async {
      final c = container(userId: null);
      c.read(_user.notifier).state = 'u2';
      await pumpEventQueue();
      verify(server.erasedAt()).called(1);
      online.add(null);
      await pumpEventQueue();
      verify(server.erasedAt()).called(1);
    });

    test('each player has a mark of their own', () async {
      when(server.erasedAt()).thenAnswer((_) async => 7000);
      final c = container();
      await notifier(c).ensureFresh();
      when(server.erasedAt()).thenAnswer((_) async => 0);
      c.read(_user.notifier).state = 'u2';
      await pumpEventQueue();
      expect(await notifier(c).knownErasedAt(), 0);
      verifyNever(device.erase('u2'));
    });
  });

  test('a stamp is never before the erasure', () async {
    prefs.store[MusicDataErasure.markKey('u1')] = '7000';
    final c = container();
    DateTime at(int ms) => DateTime.fromMillisecondsSinceEpoch(ms);
    expect(await notifier(c).stamp(at(100)), 7001);
    expect(await notifier(c).stamp(at(9000)), 9000);
  });
}
