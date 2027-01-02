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

// MANUAL-DEMO entry point — NOT part of the shipping app. Runs the real Sounds
// screen on a device or a simulator with the in-memory data of the tests: every
// kind of card, the windows, a refused proposal. Nothing is heard.
//   flutter run -d <device> -t test/demo/soundfont_demo_main.dart
//   (add --dart-define=DRUMS=true for the drum kits)

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:music/screens/soundfonts_screen.dart';
import 'package:music/services/private_soundfont_service.dart';

import '../support/localized.dart';
import '../support/sounds_scene.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  final scene = const bool.fromEnvironment('DRUMS')
      ? SoundsScene.drawnKits()
      : SoundsScene.drawnPianos(
          library: const [
            RemoteSoundFont(
              id: 'remote-old',
              label: 'Vieux piano droit',
              sizeBytes: 4 * 1024 * 1024,
              proposalStatus: 'rejected',
              rejectionReason: 'licence non précisée',
            ),
          ],
        );
  runApp(
    ProviderScope(
      overrides: scene.overrides,
      child: localizedApp(const SoundFontsScreen(), locale: const Locale('fr')),
    ),
  );
}
