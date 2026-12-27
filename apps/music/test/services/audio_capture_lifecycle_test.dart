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

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/services/audio_capture_service.dart';
import 'package:music/src/rust/api/audio_input.dart';
import 'package:music/src/rust/frb_generated.dart';

/// The engine's capture, with the rule of `run_input_calibration`: a measure
/// closes the capture unless it was open when the measure began. A hand fake:
/// what matters is this rule, which a mock would not hold.
class _Engine implements RustLibApi {
  bool capturing = false;
  late Completer<InputCalibrationResult> measure;

  void reset() {
    capturing = false;
    measure = Completer();
  }

  @override
  bool crateApiAudioInputAudioInputIsCapturing() => capturing;

  @override
  bool crateApiAudioInputAudioInputStartCapture() => capturing = true;

  @override
  void crateApiAudioInputAudioInputStopCapture() => capturing = false;

  @override
  Future<InputCalibrationResult> crateApiAudioInputRunInputCalibration() async {
    final was = capturing;
    capturing = true;
    final result = await measure.future;
    if (!was) capturing = false;
    return result;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel(PlatformAudioCaptureService.channelName);
  const heard = InputCalibrationResult(detected: true, latencyMs: 60);
  const settle = Duration(milliseconds: 350);
  final engine = _Engine();

  late bool session;
  late String permission;
  late Future<bool> Function() ask;

  setUpAll(() => RustLib.initMock(api: engine));

  setUp(() {
    engine.reset();
    session = false;
    permission = 'granted';
    ask = () async => true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          switch (call.method) {
            case 'permissionStatus':
              return permission;
            case 'requestPermission':
              return ask();
            case 'beginCaptureSession':
              return session = true;
            case 'endCaptureSession':
              session = false;
          }
          return null;
        });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  for (final (name, make) in <(String, AudioCaptureService Function())>[
    ('phone', PlatformAudioCaptureService.new),
    ('desktop', EngineAudioCaptureService.new),
  ]) {
    group(name, () {
      test('a measure alone leaves nothing open', () async {
        final service = make();
        final run = service.runCalibration();
        await Future<void>.delayed(settle);
        expect(engine.capturing, isTrue);
        engine.measure.complete(heard);
        expect((await run)?.latencyMs, 60);
        expect(engine.capturing, isFalse);
        expect(session, isFalse);
      });

      test('a capture opened just before a measure survives it', () async {
        final service = make();
        // "Use the microphone": the player opens, the page measures.
        final begin = service.beginCapture();
        final run = service.runCalibration();
        expect(await begin, isTrue);
        await Future<void>.delayed(settle);
        engine.measure.complete(heard);
        await run;
        expect(engine.capturing, isTrue);
      });

      test('a capture opened during a measure survives it', () async {
        final service = make();
        final run = service.runCalibration();
        await Future<void>.delayed(settle);
        expect(await service.beginCapture(), isTrue);
        engine.measure.complete(heard);
        await run;
        expect(engine.capturing, isTrue);
      });

      test('given up during a measure, nothing stays open', () async {
        final service = make();
        await service.beginCapture();
        final run = service.runCalibration();
        await Future<void>.delayed(settle);
        await service.endCapture();
        engine.measure.complete(heard);
        await run;
        expect(engine.capturing, isFalse);
        expect(session, isFalse);
      });
    });
  }

  test('given up while it opens, the capture stays closed', () async {
    final service = PlatformAudioCaptureService();
    final begin = service.beginCapture();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await service.endCapture();
    expect(await begin, isFalse);
    expect(engine.capturing, isFalse);
    expect(session, isFalse);
  });

  test('without the permission nothing opens', () async {
    permission = 'denied';
    expect(await PlatformAudioCaptureService().beginCapture(), isFalse);
    // Android: the setup page asks, not the capture.
    permission = 'undetermined';
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(await PlatformAudioCaptureService().beginCapture(), isFalse);
    expect(engine.capturing, isFalse);
  });

  test('on iOS the capture waits for the answer to the prompt', () async {
    permission = 'undetermined';
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final answer = Completer<bool>();
    ask = () => answer.future;
    final begin = PlatformAudioCaptureService().beginCapture();
    await Future<void>.delayed(settle);
    expect(engine.capturing, isFalse);
    answer.complete(true);
    expect(await begin, isTrue);
    expect(engine.capturing, isTrue);
  });
}
