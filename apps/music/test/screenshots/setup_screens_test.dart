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

/// The pages that set up a piano, a kit or a microphone, the notes received
/// live, the help and the signs, to be compared with the drawings of the same
/// name in `design/music/project`. Tagged `golden` so the cross-platform gate
/// skips it; refresh with:
///   flutter test --tags golden test/screenshots/setup_screens_test.dart \
///     --update-goldens
@Tags(['golden'])
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:music/screens/drum_calibration_screen.dart';
import 'package:music/screens/credits_screen.dart';
import 'package:music/screens/help_screen.dart';
import 'package:music/screens/input_choice_screen.dart';
import 'package:music/screens/microphone_setup_screen.dart';
import 'package:music/screens/midi_monitor_screen.dart';
import 'package:music/screens/notation_glossary_screen.dart';
import 'package:music/services/audio_capture_service.dart';
import 'package:music/services/audio_service.dart';
import 'package:music/services/connectivity_service.dart';
import 'package:music/services/midi_service.dart';
import 'package:music/services/notation_engine.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/services/score_asset_source.dart';
import 'package:music/src/rust/api/audio_input.dart' show InputRouteKind;
import 'package:music/src/rust/api/midi.dart' show MidiEvent, MidiEventKind;
import 'package:music/state/acoustic_input_access.dart';
import 'package:music/state/community_invite.dart';
import 'package:music/state/drum_input_mapping_notifier.dart';
import 'package:music/state/input_calibration_notifier.dart';
import 'package:music/state/instrument_context.dart';
import 'package:music/state/notation_data.dart';
import 'package:music/state/notation_notifier.dart';
import 'package:music/state/player_input_source.dart';
import 'package:music/state/player_notifier.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/src/rust/api/musicxml.dart';

import '../state/input_calibration_notifier_test.mocks.dart';
import '../support/fakes.dart';
import '../support/hub_harness.dart' show FixedNetwork;
import 'package:music/theme/redesign_theme.dart';

import '../support/localized.dart';
import '../support/notation_fakes.dart';
import '../support/prefs_fakes.dart';
import '../support/screen_shots.dart';

const _groove = CatalogEntry(
  id: 'sample',
  title: 'Groove ouvert',
  composer: 'Cymbra',
  assetPath: 'assets/scores/beginner/sample.musicxml',
  level: PracticeLevel.beginner,
);

class _Notation extends Notation {
  @override
  NotationData build() => NotationData(document: sampleDrumDocument());
}

/// A device, what is plugged in it, and the notes it receives.
class _Desk {
  _Desk(this.tester);

  final WidgetTester tester;
  late final FakeMidiService midi;
  late final ProviderContainer container;
  final capture = MockAudioCaptureService();
  int _at = 0;
  bool _drums = false;

  Future<void> open(
    Widget screen, {
    String? port,
    bool drums = false,
    CaptureRoute route = _inside,
    double? delay,
    bool allowed = true,
    Completer<CalibrationMeasurement?>? measure,
    ScoreDocument? document,
  }) async {
    _drums = port == 'Kit';
    final audio = RecordingAudioService();
    midi = FakeMidiService(ports: [?port], connected: port);
    when(capture.routeChanges()).thenAnswer((_) => const Stream.empty());
    when(capture.activeRoute()).thenAnswer((_) async => route);
    when(capture.supportsDeviceSelection).thenReturn(false);
    when(capture.listInputs()).thenAnswer((_) async => const []);
    when(capture.permissionStatus()).thenAnswer(
      (_) async => allowed
          ? InputPermissionStatus.granted
          : InputPermissionStatus.denied,
    );
    when(
      capture.runCalibration(),
    ).thenAnswer((_) => measure?.future ?? Future.value());
    container = ProviderContainer(
      overrides: [
        midiServiceProvider.overrideWithValue(midi),
        audioServiceProvider.overrideWithValue(audio),
        audioCaptureServiceProvider.overrideWithValue(capture),
        acousticInputEnabledProvider.overrideWithValue(true),
        connectivityServiceProvider.overrideWithValue(
          const FixedNetwork(offline: false),
        ),
        scoreSourceProvider.overrideWithValue(FakeScoreSource()),
        scoreAssetSourceProvider.overrideWithValue(FakeScoreAssetSource()),
        scoreCatalogProvider.overrideWithValue(const [_groove]),
        notationEngineProvider.overrideWithValue(
          FakeNotationEngine(document: document),
        ),
        communityInviteEnabledProvider.overrideWithValue(true),
        effectiveInstrumentContextProvider.overrideWithValue(
          drums ? AppInstrument.drums : AppInstrument.keyboard,
        ),
        if (drums) notationProvider.overrideWith(_Notation.new),
        preferencesServiceProvider.overrideWithValue(
          FakePreferencesService({
            if (delay != null)
              InputCalibration.prefsKey: jsonEncode({route.name: delay}),
          }),
        ),
      ],
    );
    container.listen(playerProvider, (_, _) {}, fireImmediately: true);
    await container.read(drumInputMappingStoreProvider.notifier).restored;
    if (document != null) {
      container.read(selectedScoreProvider.notifier).select(_groove);
    }
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: localizedApp(screen, locale: const Locale('fr')),
      ),
    );
    await settle();
  }

  /// Opens [screen] over another one, as from the menu.
  Future<void> push(Widget screen, {bool drums = false}) async {
    await open(
      _opener(
        (context) => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => RedesignTheme(child: screen)),
        ),
      ),
      drums: drums,
    );
    await tap('ouvrir');
  }

  Future<void> settle([int frames = 12]) async {
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> tap(Object target) async {
    final finder = target is String ? find.text(target) : target as Finder;
    await tester.tap(finder.first);
    await settle(16);
  }

  Future<void> play(int pitch, {int velocity = 84, bool held = false}) async {
    for (final kind in [
      MidiEventKind.noteOn,
      if (!held) MidiEventKind.noteOff,
    ]) {
      midi.emit(
        MidiEvent(
          kind: kind,
          pitch: pitch,
          velocity: velocity,
          channel: _drums ? 9 : 0,
          timestampMs: BigInt.from(_at += 100),
        ),
      );
      await tester.pump();
      await tester.pump();
    }
  }

  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    container.dispose();
    await midi.close();
  }
}

const _inside = CaptureRoute(
  name: 'Micro',
  kind: InputRouteKind.builtin,
  refusedBluetooth: false,
);
const _headset = CaptureRoute(
  name: 'Casque sans fil',
  kind: InputRouteKind.bluetooth,
  refusedBluetooth: true,
);

typedef _Scene = Future<void> Function(_Desk desk);

final Map<String, _Scene> _pages = {
  'direct-notes': (d) async {
    await d.open(const MidiMonitorScreen(), port: 'Clavier');
    for (final (pitch, velocity) in const [
      (71, 60),
      (72, 84),
      (67, 110),
      (64, 84),
      (60, 60),
      (62, 60),
      (65, 60),
    ]) {
      await d.play(pitch, velocity: velocity);
    }
    await d.play(69, held: true);
    await d.settle();
  },
  'direct-attente': (d) => d.open(const MidiMonitorScreen(), port: 'Clavier'),
  'direct-absent': (d) => d.open(const MidiMonitorScreen()),
  'batterie-direct-frappes': (d) async {
    await d.open(
      const MidiMonitorScreen(drums: true),
      port: 'Kit',
      drums: true,
    );
    for (final pad in const [42, 38, 48, 49, 42, 36, 38]) {
      await d.play(pad, velocity: 96);
    }
    await d.settle();
  },
  'batterie-direct-inconnu': (d) async {
    await d.open(
      const MidiMonitorScreen(drums: true),
      port: 'Kit',
      drums: true,
    );
    for (final pad in const [42, 36, 38, 97]) {
      await d.play(pad, velocity: 96);
    }
    await d.settle();
  },
  'micro-choix': (d) async {
    await d.open(_opener(openInputChoice));
    await d.tap('ouvrir');
    await d.tap(find.byKey(const Key('input-microphone')));
  },
  'micro-ecoute': (d) async {
    await d.open(
      _opener(openMicrophoneSetup),
      measure: Completer<CalibrationMeasurement?>(),
    );
    await d.tap('ouvrir');
  },
  'micro-regle': (d) => _microphone(d, delay: 64),
  'micro-lent': (d) => _microphone(d, delay: 162),
  'micro-rien': _microphone,
  'micro-refuse': (d) => _microphone(d, allowed: false),
  'micro-sans-fil': (d) => _microphone(d, route: _headset),
  'batterie-regler-kit': (d) async {
    await _setUp(d);
    await d.tap(find.byKey(const Key('calibration-finish')));
  },
  'batterie-regler-kit-morceau': (d) async {
    await d.open(
      const DrumCalibrationScreen(forPiece: true),
      port: 'Kit',
      document: drumDocumentOf(const [36, 38, 42, 48, 43, 49]),
    );
    final store = d.container.read(drumInputMappingStoreProvider.notifier);
    for (final (i, id)
        in d.container.read(playerProvider).calibrationTargets.indexed) {
      store.setPiece('Kit', id, 20 + i);
    }
    await d.settle();
  },
  'batterie-regler-piece': _setUp,
  'batterie-regler-conflit': (d) async {
    await _setUp(d);
    await d.play(38);
    await d.settle();
  },
};

/// Kept beside the menu: the drawing has it, the picture does not.
final Map<String, _Scene> _besideMenu = {
  'aide': (d) => d.push(const HelpScreen()),
  'credits-sons': (d) async {
    await d.push(const CreditsScreen());
    // Every group is on the page, except on a phone.
    final sounds = find.text('Sons');
    if (sounds.evaluate().isEmpty) return;
    await d.tester.tap(sounds);
    await d.settle();
  },
  'aide-recherche': (d) async {
    await d.push(const HelpScreen());
    await d.tester.enterText(find.byType(TextField), 'score');
    await d.settle();
  },
  'lire': (d) => _signs(d, sign: 'Dièse'),
  'lire-cles': (d) => _signs(d, theme: 'Clés et repères'),
  'lire-nuances': (d) => _signs(d, theme: 'Nuances', sign: 'Crescendo'),
  'lire-reprises': (d) => _signs(d, theme: 'Reprises', sign: 'Fin de reprise'),
  'batterie-lire': (d) => _signs(d, sign: 'Charley ouvert', drums: true),
  'batterie-lire-reperes': (d) => _signs(d, theme: 'Repères', drums: true),
};

Future<void> _signs(
  _Desk d, {
  String? theme,
  String? sign,
  bool drums = false,
}) async {
  await d.push(const NotationGlossaryScreen(), drums: drums);
  for (final text in [?theme, ?sign]) {
    final list = find.descendant(
      of: find.byType(CustomScrollView),
      matching: find.byType(Scrollable),
    );
    if (find.text(text).evaluate().isEmpty) {
      await d.tester.scrollUntilVisible(
        find.text(text),
        80,
        scrollable: list.first,
      );
      await d.tester.drag(list.first, const Offset(0, -112));
      await d.settle();
      // On a phone the sign is then above the list: back to its heading.
      if (find.text(text).evaluate().isEmpty) {
        await d.tester.drag(list.first, const Offset(0, 206));
        await d.settle();
      }
    } else if (text == theme) {
      await d.tester.ensureVisible(find.text(text).first);
    }
    await d.tap(text);
  }
}

Widget _opener(void Function(BuildContext) open) => Scaffold(
  body: Builder(
    builder: (context) =>
        TextButton(onPressed: () => open(context), child: const Text('ouvrir')),
  ),
);

Future<void> _microphone(
  _Desk d, {
  double? delay,
  bool allowed = true,
  CaptureRoute route = _inside,
}) async {
  await d.open(
    _opener(openMicrophoneSetup),
    delay: delay,
    allowed: allowed,
    route: route,
  );
  d.container
      .read(storedInputSourceProvider.notifier)
      .select(PlayerInputSource.microphone);
  await d.tap('ouvrir');
}

/// The bass drum, the snare and the hi-hat are set, and the high tom is asked
/// for. The other zones of a pad are left out.
Future<void> _setUp(_Desk d) async {
  await d.open(const DrumCalibrationScreen(), port: 'Kit');
  await d.tap(find.byKey(const Key('calibration-start')));
  final none = find.byKey(const Key('calibration-skip'));
  await d.play(36);
  await d.play(38);
  await d.settle();
  await d.tap(none);
  await d.play(24);
  await d.settle();
  await d.tap(none);
  await d.tap(none);
}

void main() {
  WidgetsApp.debugAllowBannerOverride = false;

  void picture(String name, Shot shot, _Scene scene) {
    final file = 'Refonte-$name-${shot.suffix}';
    testWidgets(file, (tester) async {
      await shot.on(() async {
        setDevice(tester, shot);
        if (shot.size.width < 956) {
          tester.view
            ..padding = const FakeViewPadding(bottom: 21)
            ..viewPadding = const FakeViewPadding(bottom: 21);
        }
        tester.view
          ..physicalSize = shot.size
          ..devicePixelRatio = 1;
        final desk = _Desk(tester);
        await scene(desk);
        await expectShot(file);
        await desk.close();
      });
    });
  }

  for (final MapEntry(key: name, value: scene) in _pages.entries) {
    for (final shot in wholeShots()) {
      picture(name, shot, scene);
    }
  }
  for (final MapEntry(key: name, value: scene) in _besideMenu.entries) {
    for (final shot in shots(
      phone: drawnPhone,
      tablet: const Size(1176, 1032),
      computer: drawnComputer,
    )) {
      picture(name, shot, scene);
    }
  }
}
