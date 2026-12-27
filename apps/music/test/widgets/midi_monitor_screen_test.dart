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

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/components/kit_picture.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/screens/drum_calibration_screen.dart';
import 'package:music/screens/microphone_setup_screen.dart';
import 'package:music/screens/midi_monitor_screen.dart';
import 'package:music/services/audio_capture_service.dart';
import 'package:music/services/audio_service.dart';
import 'package:music/services/midi_service.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/state/acoustic_input_access.dart';
import 'package:music/state/drum_input_mapping_notifier.dart';
import 'package:music/state/midi_monitor.dart';
import 'package:music/state/notation_data.dart';
import 'package:music/state/notation_notifier.dart';
import 'package:music/state/midi_monitor_notifier.dart';
import 'package:music/src/rust/api/midi.dart' show MidiEvent;
import 'package:music/state/player_input_source.dart';
import 'package:music/state/player_notifier.dart';
import 'package:music/widgets/keep_screen_awake.dart';

import '../support/fakes.dart';
import '../support/localized.dart';
import '../support/notation_fakes.dart';
import '../support/prefs_fakes.dart';

/// A [Notation] fixed to a parsed document, so the monitor sees a percussion
/// score's kit without byte sources.
class _FixedNotation extends Notation {
  _FixedNotation(this._value);
  final NotationData _value;
  @override
  NotationData build() => _value;
}

void main() {
  late FakeMidiService midi;
  late RecordingAudioService audio;
  late ProviderContainer container;
  late MidiMonitorProvider monitor;

  Future<void> pump(
    WidgetTester tester, {
    List<String> ports = const ['Drum kit'],
    String? connected = 'Drum kit',
    bool percussion = false,
    bool drums = false,
    bool mic = false,
    Locale? locale,
  }) async {
    monitor = midiMonitorProvider(drums: drums || percussion);
    midi = FakeMidiService(ports: ports, connected: connected);
    audio = RecordingAudioService();
    container = ProviderContainer(
      overrides: [
        midiServiceProvider.overrideWithValue(midi),
        scoreSourceProvider.overrideWithValue(FakeScoreSource()),
        audioServiceProvider.overrideWithValue(audio),
        preferencesServiceProvider.overrideWithValue(FakePreferencesService()),
        acousticInputEnabledProvider.overrideWithValue(mic),
        audioCaptureServiceProvider.overrideWithValue(
          const UnavailableAudioCaptureService(),
        ),
        // The default demo score is a KEYBOARD one, where the kit vocabulary —
        // and the input mapping with it (design D8) — does not apply.
        if (percussion)
          notationProvider.overrideWith(
            () => _FixedNotation(NotationData(document: sampleDrumDocument())),
          ),
      ],
    );
    // The monitor reads the loaded score's kit off the player, so the player has
    // to be alive — as it is in the app, where this screen is opened from it.
    container.listen(playerProvider, (_, _) {}, fireImmediately: true);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: localizedApp(MidiMonitorScreen(drums: drums), locale: locale),
      ),
    );
    // Twice: the player loads its score on a future, and a half-loaded player
    // leaves that future pending into teardown.
    await tester.pump();
    await tester.pump();
  }

  /// Emit and let the event land. The fake's broadcast controller delivers on a
  /// microtask, so a single `pump` paints the frame *before* the listener has
  /// run — the monitor would look inert when it is merely one turn behind.
  Future<void> emit(WidgetTester tester, MidiEvent event) async {
    midi.emit(event);
    await tester.pump();
    await tester.pump();
  }

  Future<void> teardown(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    // Settle before disposing: the framework asserts no timer outlives the tree,
    // and the player schedules its score load on one.
    await tester.pumpAndSettle();
    container.dispose();
    await midi.close();
  }

  testWidgets('a note shows its name, its strength and its raw values', (
    tester,
  ) async {
    await pump(tester);
    await emit(tester, noteOnEvent(69));
    final last = tester.widget<Text>(
      find.byKey(const Key('midi-monitor-last')),
    );
    expect(last.data, 'A');
    expect(find.text('A 4'), findsOneWidget);
    expect(find.textContaining('Note 69 ·'), findsOneWidget);
    await teardown(tester);
  });

  testWidgets('a key reads held until its release, which has no row', (
    tester,
  ) async {
    await pump(tester);
    await emit(tester, noteOnEvent(69));
    expect(find.text('Held'), findsOneWidget);
    await emit(tester, noteOffEvent(69));
    expect(find.text('Held'), findsNothing);
    expect(find.text('A 4'), findsOneWidget);
    await teardown(tester);
  });

  testWidgets('a pad the app cannot place shows its number and the way out', (
    tester,
  ) async {
    // The whole point: a stroke the app has no name for must still be visible,
    // with the number the player can read back to us.
    await pump(tester, percussion: true);
    await emit(tester, noteOnEvent(97));
    expect(find.text('Unknown pad'), findsNWidgets(2));
    expect(find.text('Pad 97'), findsOneWidget);

    await tester.tap(find.byKey(const Key('midi-monitor-set-up')));
    await tester.pumpAndSettle();
    expect(find.byType(DrumCalibrationScreen), findsOneWidget);
    await teardown(tester);
  });

  testWidgets('a stroke lights its piece on the kit', (tester) async {
    await pump(tester, drums: true);
    KitPicture kit() => tester.widget(find.byType(KitPicture));
    expect(find.text('Hit a pad'), findsOneWidget);
    await emit(tester, noteOnEvent(38));
    expect(kit().marks[KitPart.snare], KitMark.lit);
    // Without a drum score, no piece can be missing from it.
    await emit(tester, noteOnEvent(49));
    expect(find.text('Not in this piece'), findsNothing);
    await teardown(tester);
  });

  testWidgets('a piece the score never uses says so', (tester) async {
    await pump(tester, percussion: true);
    await emit(tester, noteOnEvent(49));
    expect(find.text('Not in this piece'), findsOneWidget);
    await teardown(tester);
  });

  testWidgets('waiting and no-device are different states', (tester) async {
    await pump(tester);
    expect(find.byKey(const Key('midi-monitor-empty')), findsOneWidget);
    await tester.tap(find.byKey(const Key('midi-monitor-check')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('midi-monitor-advice')), findsOneWidget);
    await teardown(tester);

    for (final drums in [false, true]) {
      await pump(tester, ports: const [], connected: null, drums: drums);
      expect(find.byKey(const Key('midi-monitor-no-device')), findsOneWidget);
      expect(find.byKey(const Key('midi-monitor-empty')), findsNothing);
      // Behind its flag, the microphone leaves no trace.
      expect(find.byKey(const Key('outcome-other')), findsNothing);
      await teardown(tester);
    }
  });

  testWidgets('without a keyboard, the microphone is a way to play', (
    tester,
  ) async {
    await pump(tester, ports: const [], connected: null, mic: true);
    await tester.tap(find.byKey(const Key('outcome-other')));
    await tester.pumpAndSettle();
    expect(find.byType(MicrophoneSetupScreen), findsOneWidget);
    expect(
      container.read(storedInputSourceProvider),
      PlayerInputSource.microphone,
    );
    await teardown(tester);
  });

  for (final (name, size) in const [
    ('phone', Size(844, 390)),
    ('tablet', Size(1376, 1032)),
  ]) {
    testWidgets('fits a $name in every language', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
      for (final locale in AppLocalizations.supportedLocales) {
        for (final drums in [false, true]) {
          await pump(tester, drums: drums, locale: locale);
          // The two ends of the keyboard, a black key, an unknown pad.
          for (final pitch in [21, 108, 61, 97]) {
            await emit(tester, noteOnEvent(pitch));
            expect(tester.takeException(), isNull);
          }
          await teardown(tester);
        }
      }
    });
  }

  testWidgets('clearing empties the read-out for the next stroke', (
    tester,
  ) async {
    // The actual workflow: clear, hit the one pad you are hunting, read it.
    await pump(tester);
    await emit(tester, noteOnEvent(38));
    await emit(tester, noteOnEvent(42));
    expect(find.byKey(const Key('midi-monitor-list')), findsOneWidget);

    await tester.tap(find.byKey(const Key('midi-monitor-clear')));
    await tester.pump();

    expect(find.byKey(const Key('midi-monitor-empty')), findsOneWidget);
    await teardown(tester);
  });

  testWidgets('the newest stroke is on top', (tester) async {
    await pump(tester);
    await emit(tester, noteOnEvent(60));
    await emit(tester, noteOnEvent(62));

    final first = tester.getTopLeft(find.text('D 4'));
    final second = tester.getTopLeft(find.text('C 4'));
    expect(
      first.dy,
      lessThan(second.dy),
      reason: 'the stroke a player is hunting is the one they just played',
    );
    await teardown(tester);
  });

  testWidgets('the history is bounded', (tester) async {
    await pump(tester);
    for (var i = 0; i < kMidiMonitorCapacity + 20; i++) {
      midi.emit(noteOnEvent(35 + (i % 40)));
    }
    await tester.pump();
    await tester.pump();

    expect(
      container.read(monitor),
      hasLength(kMidiMonitorCapacity),
      reason: 'a live read-out, not a log left open overnight',
    );
    await teardown(tester);
  });

  testWidgets('observing does not disturb the player', (tester) async {
    // The property the shared stream exists to make true: a second reader must
    // not cost the first one its events.
    await pump(tester);
    final before = container.read(playerProvider).activeNotes.length;
    await emit(tester, noteOnEvent(60));

    expect(
      container.read(playerProvider).activeNotes.length,
      greaterThan(before),
      reason: 'the player saw the same event the monitor did',
    );
    expect(container.read(monitor), isNotEmpty);
    await teardown(tester);
  });

  // Task 7.4: a wrong mapping must be as visible as a missing one, so the
  // monitor reports the translation it applied.
  group('the applied translation', () {
    testWidgets('an uncalibrated device shows one number, no arrow', (
      tester,
    ) async {
      await pump(tester, percussion: true);
      await emit(tester, noteOnEvent(31));
      expect(container.read(monitor).first.wasTranslated, isFalse);
      expect(find.byKey(const Key('midi-monitor-translated')), findsNothing);
      await teardown(tester);
    });

    testWidgets('a calibrated device shows raw and mapped', (tester) async {
      await pump(tester, percussion: true);
      container
          .read(drumInputMappingStoreProvider.notifier)
          .setPiece('Drum kit', 'kitPieceSnare', 31);
      await tester.pump();

      await emit(tester, noteOnEvent(31));
      final entry = container.read(monitor).first;
      expect(entry.pitch, 31, reason: 'the raw number is never hidden');
      expect(entry.mappedPitch, 38);
      expect(entry.wasTranslated, isTrue);
      expect(find.byKey(const Key('midi-monitor-translated')), findsOneWidget);
      await teardown(tester);
    });

    testWidgets('the reading follows the translated number', (tester) async {
      // The monitor must not still call 31 unknown after the player calibrated
      // it — that would contradict the sound they just heard.
      await pump(tester, percussion: true);
      await emit(tester, noteOnEvent(31));
      expect(
        container.read(monitor).first.resolution,
        MidiResolution.outsideTheMap,
      );

      container
          .read(drumInputMappingStoreProvider.notifier)
          .setPiece('Drum kit', 'kitPieceSnare', 31);
      await tester.pump();
      await emit(tester, noteOnEvent(31));
      final entry = container.read(monitor).first;
      expect(entry.resolution, isNot(MidiResolution.outsideTheMap));
      expect(entry.gmName, 'Acoustic Snare');
      expect(entry.isInert, isFalse);
      await teardown(tester);
    });
  });

  testWidgets('the monitor holds the screen awake', (tester) async {
    await pump(tester);

    // The player exercises the instrument and watches; nothing touches the
    // glass (change: keep-play-surfaces-awake).
    expect(find.byType(KeepScreenAwake), findsOneWidget);
    await teardown(tester);
  });
}
