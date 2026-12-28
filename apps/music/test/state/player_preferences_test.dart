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

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/state/player_data.dart';
import 'package:music/state/player_preferences.dart';

import '../support/prefs_fakes.dart';

ProviderContainer _container(FakePreferencesService prefs) {
  final c = ProviderContainer(
    overrides: [preferencesServiceProvider.overrideWithValue(prefs)],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('defaults when nothing is stored', () {
    final c = _container(FakePreferencesService());
    final p = c.read(playerPreferencesProvider);
    expect(p.hands, Hand.both);
    expect(p.speed, 1.0);
    expect(p.metronome, isFalse);
    expect(p.keyboardRange, KeyboardRangeMode.auto);
    expect(p.readingAid, NoteReadingAid.name);
    expect(p.scoreSize, isNull); // resolved per form factor at use sites
    expect(p.notationTheme, NotationTheme.paper);
    expect(p.midiPort, isNull);
  });

  test('restores the persisted prefs (previous launch)', () async {
    final store = {
      PlayerPreferences.prefsKey: jsonEncode({
        'hands': 'left',
        'speed': 1.5,
        'metronome': true,
        'keyboardRange': 'keys61',
        'scoreSize': 'large',
        'notationSheet': 'dark',
        'midiPort': 'Synth',
      }),
    };
    final c = _container(FakePreferencesService(store));
    c.read(playerPreferencesProvider); // trigger build + async restore
    await Future<void>.delayed(Duration.zero);

    final p = c.read(playerPreferencesProvider);
    expect(p.hands, Hand.left);
    expect(p.speed, 1.5);
    expect(p.metronome, isTrue);
    expect(p.keyboardRange, KeyboardRangeMode.keys61);
    expect(p.scoreSize, ScoreSize.large);
    expect(p.notationTheme, NotationTheme.dark);
    expect(p.midiPort, 'Synth');
  });

  test('the update puts everyone on paper once, and keeps the rest', () async {
    final fake = FakePreferencesService({
      PlayerPreferences.prefsKey: jsonEncode({
        'speed': 1.5,
        'notationTheme': 'dark',
      }),
    });
    // Two launches, with a setting changed in between: still on paper.
    for (var launch = 0; launch < 2; launch++) {
      final c = _container(fake);
      final notifier = c.read(playerPreferencesProvider.notifier);
      await notifier.restored;
      final prefs = c.read(playerPreferencesProvider);
      expect(prefs.notationTheme, NotationTheme.paper);
      expect(prefs.speed, 1.5);
      notifier.setMetronome(enabled: true);
      await Future<void>.delayed(Duration.zero);
    }

    // Dark chosen after the update stays.
    final c = _container(fake);
    final notifier = c.read(playerPreferencesProvider.notifier);
    await notifier.restored;
    notifier.setNotationTheme(NotationTheme.dark);
    await Future<void>.delayed(Duration.zero);
    final next = _container(fake);
    await next.read(playerPreferencesProvider.notifier).restored;
    expect(
      next.read(playerPreferencesProvider).notationTheme,
      NotationTheme.dark,
    );
  });

  test('a record without scoreSize (older launch) stays unchosen', () async {
    final store = {
      PlayerPreferences.prefsKey: jsonEncode({
        'hands': 'both',
        'speed': 1.0,
        'metronome': false,
        'midiPort': null,
      }),
    };
    final c = _container(FakePreferencesService(store));
    c.read(playerPreferencesProvider);
    await Future<void>.delayed(Duration.zero);
    expect(c.read(playerPreferencesProvider).scoreSize, isNull);
  });

  test('the unchosen size resolves small on phones, medium elsewhere', () {
    expect(resolveScoreSize(null, isPhone: true), ScoreSize.small);
    expect(resolveScoreSize(null, isPhone: false), ScoreSize.medium);
    // A stored choice always wins over the form-factor default.
    expect(resolveScoreSize(ScoreSize.large, isPhone: true), ScoreSize.large);
  });

  test('each setter persists the whole record to the device', () async {
    final fake = FakePreferencesService();
    final c = _container(fake);
    final notifier = c.read(playerPreferencesProvider.notifier);

    notifier.setHands(Hand.right);
    notifier.setSpeed(1.25);
    notifier.setMetronome(enabled: true);
    notifier.setKeyboardRange(KeyboardRangeMode.keys25);
    notifier.setMidiPort('Piano');
    notifier.setScoreSize(ScoreSize.small);
    notifier.setNotationTheme(NotationTheme.paper);
    await Future<void>.delayed(Duration.zero);

    final saved =
        jsonDecode(fake.store[PlayerPreferences.prefsKey]!)
            as Map<String, dynamic>;
    expect(saved['hands'], 'right');
    expect(saved['speed'], 1.25);
    expect(saved['metronome'], isTrue);
    expect(saved['keyboardRange'], 'keys25');
    expect(saved['midiPort'], 'Piano');
    expect(saved['scoreSize'], 'small');
    expect(saved['notationSheet'], 'paper');
  });

  test('the last render mode is remembered PER instrument family', () async {
    final fake = FakePreferencesService();
    final c = _container(fake);
    final notifier = c.read(playerPreferencesProvider.notifier);

    // Two families, two memories: reading drums on the stage must not move
    // where the next piano score opens.
    notifier.setLastMode(RenderMode.stage, percussion: true);
    notifier.setLastMode(RenderMode.staff, percussion: false);
    await Future<void>.delayed(Duration.zero);
    expect(c.read(playerPreferencesProvider).percussionMode, RenderMode.stage);
    expect(c.read(playerPreferencesProvider).keyboardMode, RenderMode.staff);

    final saved =
        jsonDecode(fake.store[PlayerPreferences.prefsKey]!)
            as Map<String, dynamic>;
    expect(saved['percussionMode'], 'stage');
    expect(saved['keyboardMode'], 'staff');

    // The stage is percussion-only, so it can never be stored against the
    // keyboard — a record holding it would hand a piano score a mode it
    // cannot render.
    notifier.setLastMode(RenderMode.stage, percussion: false);
    expect(c.read(playerPreferencesProvider).keyboardMode, RenderMode.staff);
  });

  test(
    'a record written before the modes were remembered stays unchosen',
    () async {
      final fake = FakePreferencesService()
        ..store[PlayerPreferences.prefsKey] = jsonEncode({'hands': 'both'});
      final c = _container(fake);
      await c.read(playerPreferencesProvider.notifier).restored;
      expect(c.read(playerPreferencesProvider).keyboardMode, isNull);
      expect(c.read(playerPreferencesProvider).percussionMode, isNull);
    },
  );

  test('score sizes map to their notation scale factors', () {
    expect(ScoreSize.small.factor, 0.85);
    expect(ScoreSize.medium.factor, 1.0);
    expect(ScoreSize.large.factor, 1.2);
  });

  test('the reading-aid level round-trips', () async {
    final fake = FakePreferencesService();
    final c = _container(fake);
    c
        .read(playerPreferencesProvider.notifier)
        .setNoteReadingAid(NoteReadingAid.off);
    await Future<void>.delayed(Duration.zero);

    final saved =
        jsonDecode(fake.store[PlayerPreferences.prefsKey]!)
            as Map<String, dynamic>;
    expect(saved['readingAid'], 'off');

    // A fresh container restores it from that same record.
    final restored = _container(FakePreferencesService(fake.store));
    restored.read(playerPreferencesProvider);
    await Future<void>.delayed(Duration.zero);
    expect(
      restored.read(playerPreferencesProvider).readingAid,
      NoteReadingAid.off,
    );
  });

  test('a record written before the aid existed restores the rest', () async {
    // No `readingAid` key at all — the aid takes its default, the rest loads.
    final c = _container(
      FakePreferencesService({
        PlayerPreferences.prefsKey: jsonEncode({
          'hands': 'right',
          'speed': 0.75,
          'metronome': true,
        }),
      }),
    );
    c.read(playerPreferencesProvider);
    await Future<void>.delayed(Duration.zero);

    final p = c.read(playerPreferencesProvider);
    expect(p.readingAid, NoteReadingAid.name);
    expect(p.hands, Hand.right);
    expect(p.speed, 0.75);
    expect(p.metronome, isTrue);
  });

  test('the former name and rhythm level becomes the name', () async {
    final fake = FakePreferencesService({
      PlayerPreferences.prefsKey: jsonEncode({
        'hands': 'left',
        'speed': 0.5,
        'readingAid': 'nameAndRhythm',
      }),
    });
    final c = _container(fake);
    c.read(playerPreferencesProvider);
    await Future<void>.delayed(Duration.zero);

    final p = c.read(playerPreferencesProvider);
    expect(p.readingAid, NoteReadingAid.name);
    expect(p.hands, Hand.left);
    expect(p.speed, 0.5);

    // The next change writes the level that exists.
    c.read(playerPreferencesProvider.notifier).setMetronome(enabled: true);
    await Future<void>.delayed(Duration.zero);
    final saved =
        jsonDecode(fake.store[PlayerPreferences.prefsKey]!)
            as Map<String, dynamic>;
    expect(saved['readingAid'], 'name');
  });

  test('an unrecognized level falls back without losing the record', () async {
    final c = _container(
      FakePreferencesService({
        PlayerPreferences.prefsKey: jsonEncode({
          'hands': 'left',
          'speed': 1.5,
          'readingAid': 'holographicStaff',
        }),
      }),
    );
    c.read(playerPreferencesProvider);
    await Future<void>.delayed(Duration.zero);

    final p = c.read(playerPreferencesProvider);
    expect(p.readingAid, NoteReadingAid.name);
    expect(p.hands, Hand.left);
    expect(p.speed, 1.5);
  });

  test(
    'an explicit off survives — the default never overrides a choice',
    () async {
      final c = _container(
        FakePreferencesService({
          PlayerPreferences.prefsKey: jsonEncode({
            'hands': 'both',
            'readingAid': 'off',
          }),
        }),
      );
      c.read(playerPreferencesProvider);
      await Future<void>.delayed(Duration.zero);
      expect(c.read(playerPreferencesProvider).readingAid, NoteReadingAid.off);
    },
  );

  test('a corrupt stored value falls back to defaults', () async {
    final c = _container(
      FakePreferencesService({PlayerPreferences.prefsKey: 'not json'}),
    );
    c.read(playerPreferencesProvider);
    await Future<void>.delayed(Duration.zero);
    expect(c.read(playerPreferencesProvider).hands, Hand.both);
  });
}
