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

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:music/screens/microphone_setup_screen.dart';
import 'package:music/services/audio_capture_service.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/src/rust/api/audio_input.dart' show InputRouteKind;
import 'package:music/state/input_calibration_notifier.dart';
import 'package:music/widgets/input_calibration_section.dart';

import '../state/input_calibration_notifier_test.mocks.dart';
import '../support/localized.dart';
import '../support/prefs_fakes.dart';

/// The calibration section (change: add-acoustic-piano-input): route + stored
/// measurement, and one localized guidance line per failure state.
void main() {
  const builtin = CaptureRoute(
    name: 'Built-in Microphone',
    kind: InputRouteKind.builtin,
    refusedBluetooth: false,
  );

  late MockAudioCaptureService service;

  Future<ProviderContainer> pumpSection(
    WidgetTester tester, {
    CaptureRoute? route = builtin,
    Map<String, String>? seeded,
    bool stubSelection = false,
  }) async {
    service = MockAudioCaptureService();
    when(
      service.routeChanges(),
    ).thenAnswer((_) => const Stream<CaptureRoute?>.empty());
    when(service.activeRoute()).thenAnswer((_) async => route);
    when(
      service.permissionStatus(),
    ).thenAnswer((_) async => InputPermissionStatus.granted);
    if (stubSelection) {
      const scarlett = CaptureRoute(
        name: 'Scarlett 2i2',
        kind: InputRouteKind.other,
        refusedBluetooth: false,
      );
      when(service.supportsDeviceSelection).thenReturn(true);
      when(
        service.listInputs(),
      ).thenAnswer((_) async => const [builtin, scarlett]);
      when(service.selectInput(any)).thenAnswer((_) async {});
    }
    final container = ProviderContainer(
      overrides: [
        audioCaptureServiceProvider.overrideWithValue(service),
        preferencesServiceProvider.overrideWithValue(
          FakePreferencesService(seeded),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: localizedApp(
          const Scaffold(
            body: SingleChildScrollView(child: InputCalibrationSection()),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    return container;
  }

  testWidgets('shows the route and its stored measurement', (tester) async {
    await pumpSection(
      tester,
      seeded: {
        InputCalibration.prefsKey: jsonEncode({'Built-in Microphone': 85.0}),
      },
    );

    expect(find.text('Built-in microphone'), findsOneWidget);
    expect(find.text('Measured delay: 85 ms'), findsOneWidget);
  });

  testWidgets('an uncalibrated route reads as such', (tester) async {
    await pumpSection(tester);

    expect(find.text('Not calibrated yet'), findsOneWidget);
  });

  testWidgets('desktop shows the device picker and applies a choice', (
    tester,
  ) async {
    await pumpSection(tester, stubSelection: true);

    expect(find.byKey(const Key('input-device')), findsOneWidget);
    expect(find.text('System default'), findsOneWidget);

    await tester.tap(find.byKey(const Key('input-device')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Scarlett 2i2').last);
    await tester.pumpAndSettle();

    verify(service.selectInput('Scarlett 2i2')).called(1);
  });

  testWidgets('mobile offers no device picker', (tester) async {
    await pumpSection(tester);

    expect(find.byKey(const Key('input-device')), findsNothing);
  });

  testWidgets('its button opens the setup', (tester) async {
    await pumpSection(
      tester,
      seeded: {
        InputCalibration.prefsKey: jsonEncode({'Built-in Microphone': 85.0}),
      },
    );
    await tester.tap(find.byKey(const Key('open-microphone-setup')));
    await tester.pumpAndSettle();
    expect(find.byType(MicrophoneSetupScreen), findsOneWidget);
    // Measured already: nothing is measured again behind the player's back.
    verifyNever(service.runCalibration());
  });
}
