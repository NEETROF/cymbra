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
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:music/components/device_row.dart';
import 'package:music/components/input_card.dart';
import 'package:music/screens/input_choice_screen.dart';
import 'package:music/screens/microphone_setup_screen.dart';
import 'package:music/services/audio_capture_service.dart';
import 'package:music/src/rust/api/audio_input.dart' show InputRouteKind;
import 'package:music/state/player_input_source.dart';
import 'package:music/state/selected_audio_input.dart';

import '../state/input_calibration_notifier_test.mocks.dart';
import '../support/player_harness.dart';

CaptureRoute _mic(String name, InputRouteKind kind) => CaptureRoute(
  name: name,
  kind: kind,
  refusedBluetooth: kind == InputRouteKind.bluetooth,
);

void main() {
  Future<PlayerHarness> open(
    WidgetTester t, {
    bool severalMicrophones = false,
    String? port,
    List<InputChoice?>? answers,
    Size size = const Size(1400, 900),
  }) async {
    final capture = MockAudioCaptureService();
    when(capture.routeChanges()).thenAnswer((_) => const Stream.empty());
    when(capture.activeRoute()).thenAnswer((_) async => null);
    when(
      capture.permissionStatus(),
    ).thenAnswer((_) async => InputPermissionStatus.granted);
    when(capture.supportsDeviceSelection).thenReturn(severalMicrophones);
    when(capture.listInputs()).thenAnswer(
      (_) async => [
        _mic('Inside', InputRouteKind.builtin),
        _mic('Desk', InputRouteKind.usb),
        _mic('AirPods', InputRouteKind.bluetooth),
      ],
    );
    final h = PlayerHarness(t);
    await h.open(
      port: port,
      size: size,
      overrides: [audioCaptureServiceProvider.overrideWithValue(capture)],
      screen: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              final answer = await openInputChoice(context);
              answers?.add(answer);
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    h.container.listen(selectedAudioInputProvider, (_, _) {});
    await h.settle();
    await h.tap(find.text('open'));
    return h;
  }

  bool selected(String key) =>
      (find.byKey(Key(key)).evaluate().single.widget as InputCard).selected;

  testWidgets('the cable is the first answer, and names the piano', (t) async {
    final answers = <InputChoice?>[];
    final h = await open(t, port: 'Digital Piano', answers: answers);
    expect(selected('input-cable'), isTrue);
    expect(find.text('Digital Piano'), findsOneWidget);
    await h.tap('input-continue');
    await h.settle(16);
    expect(answers, [InputChoice.cable]);
    expect(find.byType(InputChoiceScreen), findsNothing);
    await h.close();
  });

  testWidgets('leaving with the arrow is no answer', (t) async {
    final answers = <InputChoice?>[];
    final h = await open(t, answers: answers, size: const Size(956, 440));
    await h.tap('page-back');
    expect(answers, [null]);
    await h.close();
  });

  testWidgets('a phone goes from the microphone to its measure', (t) async {
    final h = await open(t);
    await h.tap('input-microphone');
    expect(selected('input-microphone'), isTrue);
    expect(
      h.container.read(storedInputSourceProvider),
      PlayerInputSource.microphone,
    );
    await h.tap('input-continue');
    expect(find.byType(MicrophoneSetupScreen), findsOneWidget);
    await h.close();
  });

  testWidgets('a computer chooses among its microphones', (t) async {
    final h = await open(t, severalMicrophones: true);
    await h.tap('input-microphone');
    await h.tap('input-continue');
    DeviceRow card(String name) =>
        find.byKey(Key('microphone-$name')).evaluate().single.widget
            as DeviceRow;
    // Nothing chosen: the built-in one is used. A wireless one is too slow.
    expect(card('Inside').selected, isTrue);
    expect(card('AirPods').onTap, isNull);
    await h.tap('microphone-Desk');
    expect(card('Desk').selected, isTrue);
    expect(h.container.read(selectedAudioInputProvider).selected, 'Desk');
    await h.tap('measure-microphone');
    expect(find.byType(MicrophoneSetupScreen), findsOneWidget);
    await h.close();
  });
}
