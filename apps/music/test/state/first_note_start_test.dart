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
import 'package:music/services/audio_service.dart';
import 'package:music/services/midi_service.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/src/rust/api/musicxml.dart' show ScoreDocument;
import 'package:music/src/rust/api/score.dart';
import 'package:music/state/countdown.dart';
import 'package:music/state/notation_data.dart';
import 'package:music/state/notation_notifier.dart';
import 'package:music/state/performance_scoring.dart';
import 'package:music/state/player_data.dart';
import 'package:music/state/player_notifier.dart';
import 'package:music/state/score_font.dart';

import '../support/fakes.dart';
import '../support/notation_fakes.dart';
import '../support/prefs_fakes.dart';

class _FixedNotation extends Notation {
  _FixedNotation(this._value);
  final NotationData _value;
  @override
  NotationData build() => _value;
}

class _ReadyFont extends ScoreFont {
  @override
  KitFontStatus build() => KitFontStatus.ready;
}

/// C and E together after two seconds of rest, then G, then C again.
Score _score() => Score(
  bpm: 60,
  measures: [
    Measure(
      index: 0,
      notes: [
        for (final (pitch, start) in [
          (60, 2000),
          (64, 2000),
          (67, 3000),
          (60, 4000),
        ])
          Note(
            pitch: pitch,
            startMs: BigInt.from(start),
            durationMs: BigInt.from(800),
          ),
      ],
    ),
  ],
);

/// The first expected note starts the piece (change:
/// open-music-pieces-directly).
void main() {
  late RecordingAudioService audio;
  late ProviderContainer container;

  Player player() => container.read(playerProvider.notifier);
  PlayerData data() => container.read(playerProvider);
  ScoringData scoring() => container.read(performanceScorerProvider);

  Future<void> open({ScoreDocument? document}) async {
    audio = RecordingAudioService();
    container = ProviderContainer(
      overrides: [
        midiServiceProvider.overrideWithValue(FakeMidiService()),
        scoreSourceProvider.overrideWithValue(FakeScoreSource(_score())),
        audioServiceProvider.overrideWithValue(audio),
        preferencesServiceProvider.overrideWithValue(FakePreferencesService()),
        scoreFontProvider.overrideWith(_ReadyFont.new),
        if (document != null)
          notationProvider.overrideWith(
            () => _FixedNotation(NotationData(document: document)),
          ),
      ],
    );
    addTearDown(container.dispose);
    container
      ..listen(playerProvider, (_, _) {})
      ..listen(performanceScorerProvider, (_, _) {});
    await Future<void>.delayed(Duration.zero);
    player().arm();
  }

  test(
    'armed, the playhead rests on the first note with nothing running',
    () async {
      await open();
      expect(data().armed, isTrue);
      expect(data().isPlaying, isFalse);
      expect(data().elapsedMs, 2000);
      expect(data().expectedKeys, {60, 64});
      expect(data().expectedNotes, hasLength(2));
      player().advance(500);
      expect(data().elapsedMs, 2000);
    },
  );

  test('the first expected note starts the piece and is judged', () async {
    await open();
    player().noteOn(60);
    expect(data().armed, isFalse);
    expect(data().isPlaying, isTrue);
    expect(data().countdownMs, 0);
    expect(scoring().active, isTrue);
    expect(scoring().combo, 1);
    // Wait Mode: the other note of the chord is still awaited.
    player().advance(50);
    expect(data().blocked, isTrue);
    player().noteOn(64);
    player().advance(50);
    expect(data().elapsedMs, greaterThan(2000));
    expect(scoring().syncPercent, 100);
  });

  test('any other key only sounds', () async {
    await open();
    player()
      ..noteOn(61)
      ..noteOff(61);
    expect(audio.noteOns.single.pitch, 61);
    expect(data().armed, isTrue);
    expect(data().isPlaying, isFalse);
    expect(scoring().active, isFalse);
    // And leaves no trace in the run it did not start.
    player().noteOn(60);
    expect(scoring().combo, 1);
    expect(scoring().syncPercent, 100);
  });

  test('without Wait Mode, time runs from the first note', () async {
    await open();
    player().toggleWaitMode();
    expect(data().elapsedMs, 2000);
    player().noteOn(64);
    expect(data().countdownMs, 0);
    expect(scoring().combo, 1);
    player().advance(50);
    expect(data().elapsedMs, 2050);
    // The rest of the chord is judged on the running clock.
    player().noteOn(60);
    expect(scoring().combo, 2);
  });

  test('the starting note is not struck a second time by the app', () async {
    await open();
    player()
      ..toggleWaitMode()
      ..noteOn(60)
      ..advance(16);
    expect([for (final n in audio.noteOns) n.pitch], [60, 64]);
  });

  test('a delayed sound keeps the first note dead on time', () async {
    await open();
    player()
      ..toggleWaitMode()
      ..setOutputOffsetMs(180);
    expect(data().elapsedMs, 2180);
    expect(data().referenceMs, 2000);
    expect(data().expectedKeys, {60, 64});
    player().noteOn(60);
    expect(scoring().recentHits.single.verdict.name, 'perfect');
  });

  test('the play control gives its lead-in and its countdown', () async {
    await open();
    player().toggleWaitMode();
    player().startPlayback();
    expect(data().armed, isFalse);
    expect(data().elapsedMs, data().startMs);
    expect(data().countdownMs, kCountdownStartMs);
    expect(scoring().active, isTrue);
  });

  test('the play control has no countdown in Wait Mode', () async {
    await open();
    player().startPlayback();
    expect(data().elapsedMs, data().startMs);
    expect(data().countdownMs, 0);
  });

  test('restarting waits for the first note again', () async {
    await open();
    player()
      ..noteOn(60)
      ..noteOn(64)
      ..advance(50)
      ..restartFromTop();
    expect(data().armed, isTrue);
    expect(data().isPlaying, isFalse);
    expect(data().elapsedMs, 2000);
    expect(data().countdownMs, 0);
    expect(scoring().active, isFalse);
  });

  test('rewinding an armed piece leaves it armed', () async {
    await open(document: sampleFourMeasureDocument());
    final before = data().elapsedMs;
    player().rewindOneMeasure();
    expect(data().armed, isTrue);
    expect(data().elapsedMs, before);
  });

  test('one hand only: the piece waits for that hand', () async {
    await open(document: sampleGrandStaffDocument());
    for (final hand in [Hand.left, Hand.right]) {
      player().setSelectedHands(hand);
      final first = data().visibleNotes.reduce(
        (a, b) => a.startMs <= b.startMs ? a : b,
      );
      expect(data().armed, isTrue);
      expect(data().elapsedMs, first.startMs);
      expect(data().expectedKeys, contains(first.pitch));
    }
  });

  test('a passage waits for its own first note', () async {
    await open(document: sampleFourMeasureDocument());
    player().setPracticeRange(1, 2);
    expect(data().armed, isTrue);
    expect(data().elapsedMs, greaterThanOrEqualTo(data().startMs));
    final pitch = data().expectedKeys.first;
    player().noteOn(pitch);
    expect(data().isPlaying, isTrue);
    expect(scoring().active, isFalse, reason: 'a passage is not scored');
  });

  test('drums: a stroke of the first beat starts, once', () async {
    await open(document: sampleOpenGrooveDocument());
    player().toggleWaitMode();
    // The snare is not on the first beat.
    player().noteOn(38);
    expect(data().isPlaying, isFalse);
    player().noteOn(36);
    expect(data().isPlaying, isTrue);
    expect(scoring().combo, 1);
    audio.drumOns.clear();
    player().advance(16);
    expect([for (final s in audio.drumOns) s.key], isNot(contains(36)));
    expect([for (final s in audio.drumOns) s.key], contains(42));
  });

  group('settings', () {
    test('a note tried in the settings does not start the piece', () async {
      await open();
      player()
        ..pauseForSettings()
        ..noteOn(60);
      expect(data().isPlaying, isFalse);
      player()
        ..noteOff(60)
        ..leaveSettings(resume: true);
      expect(data().armed, isTrue);
    });

    test('a piece in progress goes on', () async {
      await open();
      player()
        ..toggleWaitMode()
        ..noteOn(60)
        ..advance(50)
        ..pauseForSettings();
      expect(data().isPlaying, isFalse);
      player().leaveSettings(resume: false);
      expect(data().isPlaying, isTrue);
      expect(data().elapsedMs, 2050);
    });

    test('a paused piece stays paused unless resumed', () async {
      await open();
      player()
        ..toggleWaitMode()
        ..noteOn(60)
        ..advance(50)
        ..setPlaying(false)
        ..pauseForSettings()
        ..leaveSettings(resume: false);
      expect(data().isPlaying, isFalse);
      player()
        ..pauseForSettings()
        ..leaveSettings(resume: true);
      expect(data().isPlaying, isTrue);
    });

    test('a setting that restarts the piece leaves it waiting', () async {
      await open();
      player()
        ..toggleWaitMode()
        ..noteOn(60)
        ..advance(50)
        ..pauseForSettings()
        ..setSelectedHands(Hand.right)
        ..leaveSettings(resume: true);
      expect(data().armed, isTrue);
      expect(data().isPlaying, isFalse);
    });
  });
}
