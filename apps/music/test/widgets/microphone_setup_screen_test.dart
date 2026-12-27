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
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/screens/microphone_setup_screen.dart';
import 'package:music/services/audio_capture_service.dart';
import 'package:music/services/audio_service.dart';
import 'package:music/services/midi_service.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/src/rust/api/audio_input.dart' show InputRouteKind;
import 'package:music/state/acoustic_input_access.dart';
import 'package:music/state/input_calibration_notifier.dart';
import 'package:music/state/player_input_source.dart';
import 'package:music/state/player_notifier.dart';
import 'package:music/widgets/mic_free_run_listener.dart';

import '../state/input_calibration_notifier_test.mocks.dart';
import '../support/fakes.dart';
import '../support/localized.dart';
import '../support/prefs_fakes.dart';

/// The microphone setup and the question asked before free play.
void main() {
  const builtin = CaptureRoute(
    name: 'Mic',
    kind: InputRouteKind.builtin,
    refusedBluetooth: false,
  );
  const headset = CaptureRoute(
    name: 'Headset',
    kind: InputRouteKind.bluetooth,
    refusedBluetooth: true,
  );

  late MockAudioCaptureService service;
  late ProviderContainer container;

  Future<void> pump(
    WidgetTester tester, {
    CaptureRoute? route = builtin,
    double? stored,
    Future<CalibrationMeasurement?> Function()? measure,
    InputPermissionStatus permission = InputPermissionStatus.granted,
    Locale? locale,
    bool open = true,
  }) async {
    service = MockAudioCaptureService();
    when(
      service.routeChanges(),
    ).thenAnswer((_) => const Stream<CaptureRoute?>.empty());
    when(service.activeRoute()).thenAnswer((_) async => route);
    when(service.permissionStatus()).thenAnswer((_) async => permission);
    when(
      service.runCalibration(),
    ).thenAnswer((_) => measure?.call() ?? Future.value());
    container = ProviderContainer(
      overrides: [
        audioCaptureServiceProvider.overrideWithValue(service),
        midiServiceProvider.overrideWithValue(FakeMidiService()),
        scoreSourceProvider.overrideWithValue(FakeScoreSource()),
        audioServiceProvider.overrideWithValue(RecordingAudioService()),
        acousticInputEnabledProvider.overrideWithValue(true),
        preferencesServiceProvider.overrideWithValue(
          FakePreferencesService({
            if (stored != null)
              InputCalibration.prefsKey: jsonEncode({'Mic': stored}),
          }),
        ),
      ],
    );
    container.listen(playerProvider, (_, _) {}, fireImmediately: true);
    container
        .read(storedInputSourceProvider.notifier)
        .select(PlayerInputSource.microphone);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: localizedApp(
          locale: locale,
          Scaffold(
            body: MicFreeRunListener(
              child: Builder(
                builder: (context) => TextButton(
                  onPressed: () => openMicrophoneSetup(context),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    if (open) {
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    container.dispose();
  }

  void waitMode(bool on) {
    if (container.read(playerProvider).waitMode != on) {
      container.read(playerProvider.notifier).toggleWaitMode();
    }
  }

  testWidgets('up to 114 ms, free play is possible', (tester) async {
    await pump(tester, stored: 114);
    expect(find.byKey(const Key('mic-ready')), findsOneWidget);
    expect(find.text('114 ms'), findsOneWidget);
    verifyNever(service.runCalibration());
    await tap(tester, 'outcome-main');
    expect(find.byType(MicrophoneSetupScreen), findsNothing);
    await close(tester);
  });

  testWidgets('beyond, only Wait Mode is offered', (tester) async {
    await pump(tester, stored: 115);
    expect(find.byKey(const Key('mic-slow')), findsOneWidget);
    expect(find.byKey(const Key('mic-ready')), findsNothing);
    await tap(tester, 'outcome-main');
    expect(find.byType(MicrophoneSetupScreen), findsNothing);
    await close(tester);
  });

  testWidgets('it measures on opening, and cancelling leaves', (tester) async {
    final measure = Completer<CalibrationMeasurement?>();
    await pump(tester, measure: () => measure.future);
    expect(find.byKey(const Key('mic-listening')), findsOneWidget);
    await tap(tester, 'mic-cancel');
    expect(find.byType(MicrophoneSetupScreen), findsNothing);

    measure.complete(const CalibrationMeasurement(latencyMs: 50));
    await tester.pumpAndSettle();
    expect(container.read(inputCalibrationProvider).measuredMs, isNull);
    await close(tester);
  });

  testWidgets('cancelling a second measure keeps the first', (tester) async {
    await pump(
      tester,
      stored: 64,
      measure: () => Completer<CalibrationMeasurement?>().future,
    );
    await tap(tester, 'outcome-other');
    expect(find.byKey(const Key('mic-listening')), findsOneWidget);
    await tap(tester, 'mic-cancel');
    expect(find.text('64 ms'), findsOneWidget);
    // Leaving the page gives the measure up as well.
    await tap(tester, 'outcome-other');
    await tap(tester, 'page-back');
    expect(
      container.read(inputCalibrationProvider).status,
      CalibrationStatus.idle,
    );
    await close(tester);
  });

  testWidgets('a microphone without a name is measured all the same', (
    tester,
  ) async {
    await pump(
      tester,
      route: null,
      measure: () async => const CalibrationMeasurement(latencyMs: 70),
    );
    expect(find.byKey(const Key('mic-ready')), findsOneWidget);
    expect(find.text('70 ms'), findsOneWidget);
    expect(container.read(micFreeRunGateProvider), MicFreeRunGate.ok);
    await close(tester);
  });

  testWidgets('a sound not heard can be tried again', (tester) async {
    var heard = false;
    await pump(
      tester,
      measure: () async =>
          heard ? const CalibrationMeasurement(latencyMs: 70) : null,
    );
    expect(find.byKey(const Key('mic-not-heard')), findsOneWidget);
    heard = true;
    await tap(tester, 'outcome-main');
    expect(find.byKey(const Key('mic-ready')), findsOneWidget);
    await close(tester);
  });

  testWidgets('a refused microphone leads to the settings and back', (
    tester,
  ) async {
    await pump(
      tester,
      permission: InputPermissionStatus.denied,
      measure: () async => const CalibrationMeasurement(latencyMs: 70),
    );
    expect(find.byKey(const Key('mic-refused')), findsOneWidget);
    await tap(tester, 'outcome-main');
    verify(service.openSystemSettings()).called(1);

    when(
      service.permissionStatus(),
    ).thenAnswer((_) async => InputPermissionStatus.granted);
    for (final state in const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('mic-ready')), findsOneWidget);
    await close(tester);
  });

  testWidgets('a refused microphone can give way to a cable', (tester) async {
    await pump(tester, permission: InputPermissionStatus.denied);
    await tap(tester, 'outcome-other');
    expect(container.read(storedInputSourceProvider), PlayerInputSource.midi);
    expect(find.byType(MicrophoneSetupScreen), findsNothing);
    await close(tester);
  });

  testWidgets('a wireless microphone is never measured', (tester) async {
    await pump(tester, route: headset);
    expect(find.byKey(const Key('mic-wireless')), findsOneWidget);
    verifyNever(service.runCalibration());
    // Taken off: the microphone of the device answers.
    when(service.activeRoute()).thenAnswer((_) async => builtin);
    await tap(tester, 'outcome-main');
    expect(find.byKey(const Key('mic-not-heard')), findsOneWidget);
    await close(tester);
  });

  group('before free play with a microphone never measured', () {
    Future<void> play(WidgetTester tester) async {
      waitMode(false);
      container.read(playerProvider.notifier).setPlaying(true);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    testWidgets('the run waits for an answer', (tester) async {
      await pump(tester, open: false);
      await play(tester);
      expect(find.byKey(const Key('mic-first-measure')), findsOneWidget);
      expect(container.read(playerProvider).isPlaying, isFalse);

      await tester.tap(find.byKey(const Key('mic-first-wait')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(container.read(playerProvider).isPlaying, isTrue);
      expect(container.read(playerProvider).waitMode, isTrue);
      container.read(playerProvider.notifier).setPlaying(false);
      await close(tester);
    });

    testWidgets('once measured, the run goes on as free play', (tester) async {
      await pump(
        tester,
        open: false,
        measure: () async => const CalibrationMeasurement(latencyMs: 70),
      );
      await play(tester);
      await tap(tester, 'mic-first-measure');
      expect(find.byKey(const Key('mic-ready')), findsOneWidget);
      await tester.tap(find.byKey(const Key('outcome-main')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(container.read(playerProvider).waitMode, isFalse);
      expect(container.read(playerProvider).isPlaying, isTrue);
      container.read(playerProvider.notifier).setPlaying(false);
      await close(tester);
    });

    testWidgets('a microphone too slow only gets a word', (tester) async {
      await pump(tester, open: false, stored: 160);
      await play(tester);
      expect(find.byKey(const Key('mic-first-measure')), findsNothing);
      expect(container.read(playerProvider).waitMode, isTrue);
      expect(container.read(playerProvider).isPlaying, isTrue);
      container.read(playerProvider.notifier).setPlaying(false);
      await tester.pump(const Duration(seconds: 5));
      await close(tester);
    });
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
        await pump(tester, locale: locale, stored: 162);
        expect(tester.takeException(), isNull);
        await close(tester);
        await pump(tester, locale: locale);
        expect(tester.takeException(), isNull);
        await close(tester);
        await pump(tester, locale: locale, route: headset);
        expect(tester.takeException(), isNull);
        await close(tester);
      }
    });
  }
}
