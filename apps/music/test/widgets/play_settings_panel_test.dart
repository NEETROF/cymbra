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
import 'package:mockito/mockito.dart';
import 'package:music/state/recent_pieces.dart';
import 'package:music/components/choice_card.dart';
import 'package:music/components/kit_piece_row.dart';
import 'package:music/components/setting_controls.dart';
import 'package:music/screens/input_choice_screen.dart';
import 'package:music/screens/midi_monitor_screen.dart';
import 'package:music/screens/measure_select_screen.dart';
import 'package:music/screens/play_settings_panel.dart';
import 'package:music/services/audio_capture_service.dart';
import 'package:music/services/audio_routing_service.dart';
import 'package:music/services/platform_info.dart';
import 'package:music/src/rust/api/audio_input.dart' show InputRouteKind;
import 'package:music/state/acoustic_input_access.dart';
import 'package:music/state/drum_input_mapping.dart';
import 'package:music/state/drum_input_mapping_notifier.dart';
import 'package:music/state/drum_kit.dart';
import 'package:music/state/input_calibration_notifier.dart';
import 'package:music/state/player_data.dart';
import 'package:music/state/player_input_source.dart';
import 'package:music/state/player_preferences.dart';
import 'package:music/widgets/play_setting_choices.dart';

import '../state/audio_routing_test.mocks.dart';
import '../state/input_calibration_notifier_test.mocks.dart';
import '../support/notation_fakes.dart';
import '../support/player_harness.dart';

const _builtin = AudioRoute(
  name: 'Built-in Output',
  kind: AudioRouteKind.builtin,
);
const _usb = AudioRoute(name: 'Scarlett 2i2', kind: AudioRouteKind.usb);
const _headset = AudioRoute(name: 'AirPods', kind: AudioRouteKind.bluetooth);

MockAudioRoutingService _routing({
  bool selectable = true,
  bool usbExperimental = false,
  List<AudioRoute> outputs = const [_builtin, _usb, _headset],
  AudioRoute? active = _builtin,
}) {
  final routing = MockAudioRoutingService();
  when(routing.supportsDeviceSelection).thenReturn(selectable);
  when(routing.marksUsbExperimental).thenReturn(usbExperimental);
  when(routing.routeChanges()).thenAnswer((_) => const Stream.empty());
  when(routing.listOutputs()).thenAnswer((_) async => outputs);
  when(routing.activeRoute()).thenAnswer((_) async => active);
  return routing;
}

/// A built-in microphone that may be used.
List<Override> _microphone() {
  final capture = MockAudioCaptureService();
  when(capture.routeChanges()).thenAnswer((_) => const Stream.empty());
  when(capture.activeRoute()).thenAnswer(
    (_) async => const CaptureRoute(
      name: 'Mic',
      kind: InputRouteKind.builtin,
      refusedBluetooth: false,
    ),
  );
  when(capture.beginCapture()).thenAnswer((_) async => true);
  when(capture.endCapture()).thenAnswer((_) async {});
  return [
    acousticInputEnabledProvider.overrideWithValue(true),
    audioCaptureServiceProvider.overrideWithValue(capture),
  ];
}

void main() {
  bool isOpen() =>
      find.byKey(const Key('play-settings-done')).evaluate().isNotEmpty;
  T one<T extends Widget>(String key) => switch (find.byKey(Key(key))) {
    final found => found.evaluate().single.widget as T,
  };

  group('first time', () {
    testWidgets('the settings show before the first piece, once', (t) async {
      final h = PlayerHarness(t);
      await h.open(stored: const {});
      expect(find.text('Before you start'), findsOneWidget);
      expect(h.data.armed, isFalse);

      // Outside the panel: nothing, they are left on purpose.
      await t.tapAt(const Offset(200, 500));
      await h.settle();
      expect(isOpen(), isTrue);

      await h.tap('play-settings-done');
      expect(isOpen(), isFalse);
      expect(h.data.armed, isTrue);
      expect(h.prefs.store['player_setup_piano'], 'true');
      expect(h.prefs.store['player_setup_drums'], isNot('true'));
      await h.close();
    });

    testWidgets('the cross counts too, for the drums', (t) async {
      final h = PlayerHarness(t);
      await h.open(
        document: sampleDrumDocument(),
        stored: const {
          'player_setup_piano': 'true',
          'coach_player_tour_seen': 'true',
        },
      );
      expect(find.byKey(const Key('inverted-kit-switch')), findsOneWidget);
      expect(find.byKey(const Key('hands')), findsNothing);
      await h.tap('play-settings-close');
      expect(h.data.armed, isTrue);
      expect(h.prefs.store['player_setup_drums'], 'true');
      await h.close();
    });

    testWidgets('later pieces open ready to play', (t) async {
      final h = PlayerHarness(t);
      await h.open();
      expect(isOpen(), isFalse);
      expect(h.data.armed, isTrue);
      await h.close();
    });
  });

  group('session', () {
    testWidgets('holds a piece in progress; the cross brings back what was', (
      t,
    ) async {
      final h = PlayerHarness(t);
      await h.open();
      h.player
        ..toggleWaitMode()
        ..setPlaying(true)
        ..advance(90);
      for (var i = 0; i < 8; i++) {
        h.player.advance(90);
      }
      expect(h.data.elapsedMs, greaterThan(h.data.openingMs));
      await h.openSettings();
      expect(h.data.isPlaying, isFalse);
      await h.tap('play-settings-close');
      expect(h.data.isPlaying, isTrue);

      h.player.setPlaying(false);
      await h.openSettings();
      await h.tap('play-settings-close');
      expect(h.data.isPlaying, isFalse);
      await h.openSettings();
      await h.tap('play-settings-done');
      expect(h.data.isPlaying, isTrue);
      await h.close();
    });

    testWidgets('a note tried in the settings does not start the piece', (
      t,
    ) async {
      final h = PlayerHarness(t);
      await h.open();
      final first = h.data.expectedKeys.first;
      await h.openSettings();
      h.player.noteOn(first);
      expect(h.data.isPlaying, isFalse);
      // Beside the panel closes it.
      await t.tapAt(const Offset(200, 500));
      await h.settle();
      expect(isOpen(), isFalse);
      expect(h.data.armed, isTrue);
      await h.close();
    });
  });

  group('Play tab', () {
    testWidgets('a keyboard piece: hands, speed, metronome, names', (t) async {
      final h = PlayerHarness(t);
      await h.open();
      await h.openSettings();
      expect(find.byKey(const Key('drum-focus-all')), findsNothing);

      await h.tap(
        find.descendant(
          of: find.byType(PlaySettingsPanel),
          matching: find.text('Left hand'),
        ),
      );
      expect(h.data.selectedHands, Hand.left);

      await h.tap('metronome');
      expect(h.data.metronomeEnabled, isTrue);

      for (final (label, aid) in const [
        ('None', NoteReadingAid.off),
        ('Name', NoteReadingAid.name),
      ]) {
        await h.tap(find.text(label));
        expect(h.data.readingAid, aid);
      }
      expect(find.text('Name and rhythm'), findsNothing);
      await h.close();
    });

    testWidgets('the passage: chosen from there, then named', (t) async {
      final h = PlayerHarness(t);
      await h.open(document: sampleFourMeasureDocument());
      await h.openSettings();
      expect(find.text('The whole piece'), findsOneWidget);

      await h.tap('choose-passage');
      await h.settle();
      expect(isOpen(), isFalse);
      expect(find.byType(MeasureSelectScreen), findsOneWidget);
      expect(h.data.isPlaying, isFalse);
      // Leaving without a choice changes nothing.
      await t.pageBack();
      await h.settle();
      expect(h.data.isSelectiveRun, isFalse);
      expect(h.data.armed, isTrue);

      h.player.setPracticeRange(1, 2);
      await h.settle();
      await h.openSettings();
      expect(find.text('Bars 2 and 3'), findsOneWidget);
      await h.close();
    });

    test('no passage without a score, or without its measures', () {
      const piece = PlayerData(measureStartMs: [0, 1000]);
      expect(canChoosePassage(piece, document: true), isTrue);
      expect(canChoosePassage(piece, document: false), isFalse);
      expect(canChoosePassage(const PlayerData(), document: true), isFalse);
    });

    testWidgets('the speed applies when the finger lifts', (t) async {
      final h = PlayerHarness(t);
      await h.open();
      await h.openSettings();
      final slider = find.descendant(
        of: find.byKey(const Key('speed')),
        matching: find.byType(Slider),
      );
      final box = t.getRect(slider);
      final finger = await t.startGesture(
        Offset(box.left + box.width * 3 / 7, box.center.dy),
      );
      await finger.moveTo(Offset(box.left + 2, box.center.dy));
      await h.settle();
      expect(find.text('25%'), findsNWidgets(2));
      expect(h.data.speed, 1);
      await finger.up();
      await h.settle();
      expect(h.data.speed, .25);
      await h.close();
    });

    testWidgets('one hand: nothing to choose between', (t) async {
      final h = PlayerHarness(t);
      await h.open(document: sampleBeamedDocument());
      await h.openSettings();
      expect(find.byKey(const Key('hands')), findsNothing);
      await h.close();
    });

    group('a piece that holds a place says', () {
      const steps = 'The 60% count at any speed, “Mastered” only at 100%.';

      Future<PlayerHarness> openHeld(
        WidgetTester t, {
        bool drums = false,
        bool played = true,
        Size size = const Size(1400, 900),
      }) async {
        final h = PlayerHarness(t);
        await h.open(size: size, document: drums ? sampleDrumDocument() : null);
        if (played) {
          await h.container
              .read(recentPiecesProvider.notifier)
              .markPlayed(kHarnessPiece, isPercussion: drums);
        }
        await h.openSettings();
        return h;
      }

      Future<void> hand(PlayerHarness h, String name) => h.tap(
        find.descendant(
          of: find.byType(PlaySettingsPanel),
          matching: find.text(name),
        ),
      );

      testWidgets('that one hand keeps the place taken', (t) async {
        final h = await openHeld(t);
        const kept =
            'With one hand, your score is kept, but the spot stays taken.';
        expect(find.text(kept), findsNothing);
        expect(find.text(steps), findsOneWidget);
        await hand(h, 'Left hand');
        expect(find.text(kept), findsOneWidget);
        await hand(h, 'Both hands');
        expect(find.text(kept), findsNothing);
        await h.close();
      });

      testWidgets('that a part of the kit keeps the place taken', (t) async {
        final h = await openHeld(t, drums: true);
        await h.tap(find.text('Hi-hat'));
        expect(
          find.text(
            'Without the hi-hat, your score is kept, but the spot stays '
            'taken.',
          ),
          findsOneWidget,
        );
        h.player.muteDrumPiece(kKickPieceId);
        await h.settle();
        expect(
          find.text(
            'Without 2 pieces of the kit, your score is kept, but the spot '
            'stays taken.',
          ),
          findsOneWidget,
        );
        await h.tap('drum-focus-all');
        expect(find.byType(SettingNotice), findsNothing);
        await h.close();
      });

      testWidgets('nothing without a place', (t) async {
        final h = await openHeld(t, played: false);
        await hand(h, 'Left hand');
        expect(find.byType(SettingNotice), findsNothing);
        expect(find.text(steps), findsNothing);
        await h.close();
      });

      testWidgets('nothing of the speed on a phone', (t) async {
        final h = await openHeld(t, size: const Size(956, 440));
        await hand(h, 'Left hand');
        expect(find.byType(SettingNotice), findsOneWidget);
        expect(find.text(steps), findsNothing);
        expect(t.takeException(), isNull);
        await h.close();
      });
    });

    testWidgets('a drum piece: pieces to practise', (t) async {
      final h = PlayerHarness(t);
      await h.open(document: sampleDrumDocument());
      await h.openSettings();
      expect(find.byKey(const Key('hands')), findsNothing);
      expect(find.byKey(const Key('reading-aid-toggle')), findsNothing);
      expect(find.byKey(const Key('drum-focus-absent-hint')), findsNothing);

      final snare = find.byKey(const Key('drum-focus-kitPieceSnare'));
      Finder only(Finder row) =>
          find.descendant(of: row, matching: find.byType(TextButton));
      await h.tap(only(snare));
      expect(h.data.mutedDrumPieces, {'kitPieceHiHat', kKickPieceId});
      await h.tap(find.text('Hi-hat'));
      expect(h.data.mutedDrumPieces, {kKickPieceId});
      await h.tap(find.text('Hi-hat'));
      expect(h.data.mutedDrumPieces, {'kitPieceHiHat', kKickPieceId});
      await h.tap('drum-focus-all');
      expect(h.data.mutedDrumPieces, isEmpty);
      await h.close();
    });

    testWidgets('a piece the kit does not have is out of reach, and why', (
      t,
    ) async {
      final h = PlayerHarness(t);
      await h.open(document: sampleDrumDocument(), port: 'Drum kit');
      h.container
          .read(drumInputMappingStoreProvider.notifier)
          .save(
            'Drum kit',
            DrumInputMapping(
              const {'kitPieceSnare': 31},
              absent: const {'kitPieceHiHat'},
            ),
          );
      await h.settle();
      await h.openSettings();
      final absent = one<KitPieceRow>('drum-focus-kitPieceHiHat');
      expect(absent.checked, isFalse);
      expect(absent.onToggle, isNull);
      expect(absent.onOnly, isNull);
      expect(one<KitPieceRow>('drum-focus-kitPieceSnare').onToggle, isNotNull);
      expect(find.byKey(const Key('drum-focus-absent-hint')), findsOneWidget);
      await h.close();
    });
  });

  group('Display tab', () {
    testWidgets('keyboard and score', (t) async {
      final h = PlayerHarness(t);
      await h.open();
      await h.openSettings('Display');
      h.player.setMode(RenderMode.staff);
      await h.settle();
      expect(find.byKey(const Key('onscreen-keyboard')), findsOneWidget);
      await h.tap('keyboard-visible');
      expect(find.byKey(const Key('onscreen-keyboard')), findsNothing);
      await h.tap(find.text('61'));
      expect(h.data.keyboardRange, KeyboardRangeMode.keys61);
      await h.tap(find.text('Large'));
      final prefs = h.container.read(playerPreferencesProvider);
      expect(prefs.scoreSize, ScoreSize.large);
      await h.tap(find.text('Paper'));
      expect(
        h.container.read(playerPreferencesProvider).notationTheme,
        NotationTheme.paper,
      );
      expect(find.byKey(const Key('inverted-kit-switch')), findsNothing);
      await h.close();
    });

    testWidgets('inverted kit instead of the keyboard, for the drums', (
      t,
    ) async {
      final h = PlayerHarness(t);
      await h.open(document: sampleDrumDocument());
      await h.openSettings('Display');
      expect(find.byKey(const Key('keyboard-size')), findsNothing);
      await h.tap('inverted-kit-switch');
      expect(h.data.invertedKit, isTrue);
      await h.close();
    });
  });

  group('Sound tab', () {
    testWidgets('own sound needs an instrument; the mute does not', (t) async {
      final h = PlayerHarness(t);
      await h.open(port: null);
      await h.openSettings('Sound');
      final own = one<SettingSwitch>('instrument-sounds-itself');
      expect(own.onChanged, isNull);
      expect(find.text('Connect your instrument to use this.'), findsOneWidget);
      expect(find.text('No keyboard connected'), findsOneWidget);
      await h.tap('score-audio-muted');
      expect(h.data.scoreAudioMuted, isTrue);
      await h.close();
    });

    testWidgets('own sound switches with an instrument', (t) async {
      final h = PlayerHarness(t);
      await h.open();
      await h.openSettings('Sound');
      await h.tap('instrument-sounds-itself');
      expect(h.data.instrumentSoundsItself, isTrue);
      await h.close();
    });

    testWidgets('the delay applies when the finger lifts', (t) async {
      final h = PlayerHarness(t);
      await h.open();
      await h.openSettings('Sound');
      final slider = find.descendant(
        of: find.byKey(const Key('sound-output-offset')),
        matching: find.byType(Slider),
      );
      await t.tapAt(t.getCenter(slider));
      await h.settle();
      expect(h.data.outputOffsetMs, 250);
      await h.close();
    });
  });

  group('instrument', () {
    testWidgets('the automatic choice, a keyboard, and back', (t) async {
      final h = PlayerHarness(t);
      await h.open(ports: const ['Piano', 'Synth']);
      await h.openSettings('Sound');
      await h.tap('instrument');
      expect(one<ChoiceCard>('instrument-auto').selected, isTrue);
      await h.tap('instrument-Synth');
      expect(h.container.read(playerPreferencesProvider).midiPort, 'Synth');
      expect(one<ChoiceCard>('instrument-Synth').selected, isTrue);
      expect(find.byKey(const Key('open-drum-calibration')), findsNothing);
      await h.tap('open-midi-monitor');
      expect(find.byType(MidiMonitorScreen), findsOneWidget);
      await t.pageBack();
      await h.settle(16);
      expect(find.byType(MidiMonitorScreen), findsNothing);
      await h.tap('play-settings-back');
      expect(find.byKey(const Key('instrument')), findsOneWidget);
      await h.close();
    });

    testWidgets('Android explains the cable when nothing is plugged in', (
      t,
    ) async {
      final h = PlayerHarness(t);
      await h.open(
        port: null,
        overrides: [isAndroidProvider.overrideWithValue(true)],
      );
      await h.openSettings('Sound');
      await h.tap('instrument');
      expect(find.textContaining('USB OTG'), findsOneWidget);
      await h.close();
    });

    testWidgets('a kit says what this piece still has to teach it', (t) async {
      final h = PlayerHarness(t);
      await h.open(document: sampleDrumDocument(), port: 'Drum kit');
      await h.openSettings('Sound');
      expect(find.text('Connected'), findsWidgets);
      await h.tap('instrument');
      expect(find.byKey(const Key('open-midi-monitor')), findsNothing);
      expect(find.byKey(const Key('open-drum-calibration')), findsOneWidget);
      String missing() => one<Text>('calibration-missing').data!;
      expect(missing(), contains('Snare'));

      final store = h.container.read(drumInputMappingStoreProvider.notifier)
        ..setPiece('Drum kit', kKickPieceId, 12)
        ..setPiece('Drum kit', 'kitPieceSnare', 31);
      await h.settle();
      expect(missing(), contains('Hi-hat'));
      expect(missing(), isNot(contains('Snare')));

      store.setPiece('Drum kit', 'kitPieceHiHat', 22);
      await h.settle();
      expect(find.byKey(const Key('calibration-missing')), findsNothing);
      expect(find.byKey(const Key('calibration-complete')), findsOneWidget);
      await h.tap('play-settings-back');
      expect(find.text('Connected, calibrated'), findsOneWidget);

      store.save(
        'Drum kit',
        DrumInputMapping(
          const {kKickPieceId: 12, 'kitPieceSnare': 31},
          absent: const {'kitPieceHiHat'},
        ),
      );
      await h.tap('instrument');
      expect(one<Text>('calibration-absent').data, contains('Hi-hat'));
      expect(find.byKey(const Key('calibration-complete')), findsNothing);
      await h.close();
    });
  });

  group('audio output', () {
    Future<PlayerHarness> page(
      WidgetTester t,
      MockAudioRoutingService routing,
    ) async {
      final h = PlayerHarness(t);
      await h.open(
        overrides: [audioRoutingServiceProvider.overrideWithValue(routing)],
      );
      await h.openSettings('Sound');
      await h.tap('sound-output');
      return h;
    }

    testWidgets('a computer: the choice, and what is really in use', (t) async {
      final routing = _routing();
      final h = await page(t, routing);
      expect(one<ChoiceCard>('output-system').selected, isTrue);
      await h.tap('output-Scarlett 2i2');
      await h.settle(24);
      verify(routing.selectOutput('Scarlett 2i2')).called(1);
      // It refused to open: the sound stays where it was, and it says so.
      expect(find.textContaining('could not be opened'), findsOneWidget);
      await t.pump(const Duration(seconds: 6));
      await h.close();
    });

    testWidgets('USB is experimental where the platform says so', (t) async {
      final h = await page(t, _routing(usbExperimental: true));
      expect(find.text('Scarlett 2i2 (experimental)'), findsOneWidget);
      await h.close();
    });

    testWidgets('a wireless output offers a delay, never imposes it', (
      t,
    ) async {
      final h = await page(t, _routing(active: _headset));
      expect(h.data.outputOffsetMs, 0);
      await h.tap(find.text('Set the delay to 200 ms'));
      expect(h.data.outputOffsetMs, kSuggestedWirelessOffsetMs);
      expect(
        find.byKey(const Key('sound-output-offset-suggestion')),
        findsNothing,
      );
      await h.close();
    });

    testWidgets('the kind decides, not the name', (t) async {
      final h = await page(
        t,
        _routing(
          active: const AudioRoute(
            name: 'Bluetooth-ish DAC',
            kind: AudioRouteKind.usb,
          ),
        ),
      );
      expect(
        find.byKey(const Key('sound-output-offset-suggestion')),
        findsNothing,
      );
      await h.close();
    });

    testWidgets('a phone: what is in use, and its own picker', (t) async {
      final routing = _routing(
        selectable: false,
        outputs: const [],
        active: _headset,
      );
      final h = await page(t, routing);
      expect(one<ChoiceCard>('output-AirPods').selected, isTrue);
      expect(find.byKey(const Key('output-system')), findsNothing);
      await h.tap('sound-output-route-picker');
      verify(routing.presentRoutePicker()).called(1);
      await h.close();
    });

    testWidgets('an output the phone does not name', (t) async {
      final h = await page(
        t,
        _routing(selectable: false, outputs: const [], active: null),
      );
      expect(find.text('Unknown output'), findsOneWidget);
      await h.close();
    });
  });

  group('the end of the microphone setup starts the piece', () {
    for (final (ms, waits) in const [(60.0, false), (160.0, true)]) {
      testWidgets('from the choice of the input, ${ms.round()} ms', (t) async {
        final h = PlayerHarness(t);
        await h.open(
          stored: {
            ...kSettingsSeen,
            InputCalibration.prefsKey: '{"Mic": $ms}',
            StoredInputSource.prefsKey: 'microphone',
          },
          overrides: _microphone(),
        );
        await h.openSettings('Sound');
        await h.tap('instrument');
        await h.settle(12);
        await h.tap('input-continue');
        await h.settle(12);
        await h.tap('outcome-main');
        await h.settle(12);
        expect(isOpen(), isFalse);
        expect(find.byType(InputChoiceScreen), findsNothing);
        expect(h.data.isPlaying, isTrue);
        expect(h.data.waitMode, waits);
        h.player.setPlaying(false);
        await h.close();
      });
    }

    testWidgets('from the live notes', (t) async {
      final h = PlayerHarness(t);
      await h.open(
        port: null,
        stored: {...kSettingsSeen, InputCalibration.prefsKey: '{"Mic": 60}'},
        overrides: _microphone(),
      );
      await h.tap('opening-help');
      await h.tap('open-midi-monitor');
      await h.settle(12);
      await h.tap('outcome-other');
      await h.settle(12);
      await h.tap('outcome-main');
      await h.settle(12);
      expect(isOpen(), isFalse);
      expect(h.data.isPlaying, isTrue);
      expect(h.data.waitMode, isFalse);
      expect(h.data.usesMicrophoneInput, isTrue);
      h.player.setPlaying(false);
      await h.close();
    });
  });

  testWidgets('every page fits a phone, at a large text size', (t) async {
    t.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final h = PlayerHarness(t);
    await h.open(
      size: const Size(956, 440),
      // The panel alone: the screen behind it has its own tests.
      screen: Scaffold(
        body: Consumer(
          builder: (context, ref, _) => TextButton(
            onPressed: () => openPlaySettings(context, ref),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await h.tap(find.text('open'));
    for (final tab in ['Display', 'Sound', 'Play']) {
      await h.tap(find.text(tab));
      expect(
        t.getRect(find.byKey(const Key('play-settings-done'))).bottom,
        lessThanOrEqualTo(440),
      );
    }
    await h.close();
  });
}
