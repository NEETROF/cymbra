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
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/state/player_preferences.dart';
import 'package:music/state/player_setup.dart';

import '../support/prefs_fakes.dart';
@GenerateNiceMocks([MockSpec<PreferencesService>()])
import 'player_setup_test.mocks.dart';

/// The settings show once per instrument (change: open-music-pieces-directly).
void main() {
  Future<ProviderContainer> launch(PreferencesService prefs) async {
    final container = ProviderContainer(
      overrides: [preferencesServiceProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    container.read(playerSetupNotifierProvider);
    await pumpEventQueue();
    return container;
  }

  PlayerSetup of(ProviderContainer c) => c.read(playerSetupNotifierProvider);

  test('a new device asks for each instrument', () async {
    final setup = of(await launch(FakePreferencesService()));
    expect(setup.loaded, isTrue);
    expect(setup.isDone(percussion: false), isFalse);
    expect(setup.isDone(percussion: true), isFalse);
  });

  test('going through the piano settings leaves the drums to ask', () async {
    final prefs = FakePreferencesService();
    (await launch(
      prefs,
    )).read(playerSetupNotifierProvider.notifier).markDone(percussion: false);
    final next = of(await launch(prefs));
    expect(next.piano, isTrue);
    expect(next.drums, isFalse);
  });

  test('each instrument is remembered', () async {
    final prefs = FakePreferencesService();
    (await launch(prefs)).read(playerSetupNotifierProvider.notifier)
      ..markDone(percussion: true)
      ..markDone(percussion: true);
    expect(of(await launch(prefs)).drums, isTrue);
  });

  test('play settings from an earlier version count for the piano', () async {
    final setup = of(
      await launch(FakePreferencesService({PlayerPreferences.prefsKey: '{}'})),
    );
    expect(setup.piano, isTrue);
    expect(setup.drums, isFalse);
  });

  test('settings written by this version do not count as seen', () async {
    final prefs = FakePreferencesService();
    await launch(prefs);
    prefs.store[PlayerPreferences.prefsKey] = '{}';
    expect(of(await launch(prefs)).piano, isFalse);
  });

  test('without storage, nothing is asked', () async {
    final prefs = MockPreferencesService();
    when(
      prefs.getString(any),
    ).thenAnswer((_) async => throw Exception('no storage'));
    final setup = of(await launch(prefs));
    expect(setup.piano && setup.drums, isTrue);
  });

  test('an answer that cannot be written holds for the session', () async {
    final prefs = MockPreferencesService();
    when(
      prefs.setString(any, 'true'),
    ).thenAnswer((_) async => throw Exception('full'));
    final container = await launch(prefs);
    container
        .read(playerSetupNotifierProvider.notifier)
        .markDone(percussion: true);
    await pumpEventQueue();
    expect(of(container).drums, isTrue);
  });
}
