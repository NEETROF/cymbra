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
import 'package:music/state/measure_notes.dart';
import 'package:music/state/notation_data.dart';
import 'package:music/state/notation_notifier.dart';
import 'package:music/state/performance_scoring.dart';
import 'package:music/state/player_data.dart';
import 'package:music/state/player_notifier.dart';

import '../support/fakes.dart';
import '../support/ornament_fakes.dart';
import '../support/prefs_fakes.dart';

class _FixedNotation extends Notation {
  @override
  NotationData build() => NotationData(document: trillDocument());
}

/// The notes a file does not print are heard and never asked for (change:
/// restyle-music-app).
void main() {
  late RecordingAudioService audio;
  late ProviderContainer container;

  Player player() => container.read(playerProvider.notifier);
  PlayerData data() => container.read(playerProvider);

  setUp(() async {
    audio = RecordingAudioService();
    container = ProviderContainer(
      overrides: [
        midiServiceProvider.overrideWithValue(FakeMidiService()),
        audioServiceProvider.overrideWithValue(audio),
        preferencesServiceProvider.overrideWithValue(FakePreferencesService()),
        notationProvider.overrideWith(_FixedNotation.new),
      ],
    );
    addTearDown(container.dispose);
    container
      ..listen(playerProvider, (_, _) {})
      ..listen(performanceScorerProvider, (_, _) {});
    await Future<void>.delayed(Duration.zero);
  });

  test('they are neither awaited, nor named, nor counted', () {
    expect(data().hiddenNotes, isNotEmpty);
    expect(data().awaitedNotes.map((n) => n.pitch), [78, 54, 76, 78]);
    // Half way through the trill, where the file writes a G.
    expect(data().requiredNotesAt(trillStartMs + 250), {78, 54});
    expect(notesPerMeasure(data()), [4]);
  });

  test('the app plays them in the hands chosen', () {
    List<int> sounding() => [for (final n in data().soundingNotes) n.pitch];
    expect(sounding().where((p) => p == 79), hasLength(4));
    player().setSelectedHands(Hand.left);
    expect(sounding(), [54]);
    player().setSelectedHands(Hand.right);
    expect(sounding().where((p) => p == 79), hasLength(4));
  });

  test('in Wait Mode the piece goes through them without stopping', () {
    player().arm();
    player()
      ..noteOn(78)
      ..noteOn(54);
    for (var i = 0; i < 60; i++) {
      player().advance(50);
    }
    expect(data().elapsedMs, afterTrillMs, reason: 'the next printed note');
    expect(data().blocked, isTrue);
    expect(audio.noteOns.where((n) => n.pitch == 79), hasLength(4));
  });
}
