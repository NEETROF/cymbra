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

/// The windows of the Sounds screen, to be compared with
/// `design/music/project/Refonte-{son-*,sons-proposes,proposer-son*}`.
/// Tagged `golden`; refresh with:
///   flutter test --tags golden test/screenshots/sound_windows_test.dart \
///     --update-goldens
@Tags(['golden'])
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/screens/soundfonts_screen.dart';
import 'package:music/services/private_soundfont_service.dart';
import 'package:music/services/soundfont_importer.dart';

import '../support/localized.dart';
import '../support/screen_shots.dart';
import '../support/sounds_scene.dart';

const _library = [
  RemoteSoundFont(
    id: 'remote-salon',
    label: 'Piano du salon',
    sizeBytes: 1,
    proposalStatus: 'pending',
  ),
  RemoteSoundFont(
    id: 'remote-old',
    label: 'Vieux piano droit',
    sizeBytes: 1,
    proposalStatus: 'rejected',
    rejectionReason: 'licence non précisée',
  ),
  RemoteSoundFont(
    id: 'remote-lyon',
    label: 'Clavecin de Lyon',
    sizeBytes: 1,
    proposalStatus: 'accepted',
  ),
];

/// Opens [action] in the menu of [sound].
Future<void> Function(WidgetTester, SoundsScene) _menu(
  String sound,
  String action,
) => (tester, _) async {
  final button = find.byTooltip('Autres actions pour $sound');
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
  await tester.tap(find.text(action));
  await tester.pumpAndSettle();
};

Future<void> _add(WidgetTester tester, SoundsScene scene) async {
  scene.importer.picked = PickedSoundFont(
    bytes: Uint8List(38 * 1024 * 1024),
    suggestedLabel: 'Piano du salon',
    fileName: 'piano-du-salon.sf2',
  );
  await tester.tap(find.byKey(const Key('sounds-add')));
  await tester.pumpAndSettle();
}

final _windows =
    <
      String,
      (SoundsScene Function(), Future<void> Function(WidgetTester, SoundsScene))
    >{
      'son-ajouter': (SoundsScene.drawnPianos, _add),
      'son-ajout-batterie': (SoundsScene.drawnKits, _add),
      'son-refus': (
        SoundsScene.drawnPianos,
        (tester, scene) async {
          scene.importer
            ..throwInvalid = true
            ..invalidName = 'piano-du-salon.sf3';
          await tester.tap(find.byKey(const Key('sounds-add')));
          await tester.pumpAndSettle();
        },
      ),
      'son-renommer': (
        SoundsScene.drawnPianos,
        _menu('Piano de la maison', 'Renommer'),
      ),
      'son-supprimer': (
        SoundsScene.drawnPianos,
        _menu('Piano de la maison', 'Supprimer'),
      ),
      'proposer-son': (
        SoundsScene.drawnPianos,
        _menu('Piano de la maison', 'Proposer ce son à tous'),
      ),
      'sons-proposes': (
        () => SoundsScene.drawnPianos(library: _library),
        _menu('Piano du salon', 'Mes sons proposés'),
      ),
      'proposer-son-refuse': (
        () => SoundsScene.drawnPianos(library: _library),
        _menu('Vieux piano droit', 'Proposer à nouveau'),
      ),
    };

void main() {
  WidgetsApp.debugAllowBannerOverride = false;
  for (final MapEntry(key: name, value: (scene, open)) in _windows.entries) {
    for (final shot in contentShots()) {
      final file = 'Refonte-$name-${shot.suffix}';
      testWidgets(file, (tester) async {
        await shot.on(() async {
          setContent(tester, shot);
          final sounds = scene();
          await tester.pumpWidget(
            ProviderScope(
              overrides: sounds.overrides,
              child: localizedApp(
                const SoundFontsScreen(),
                locale: const Locale('fr'),
              ),
            ),
          );
          await tester.pumpAndSettle();
          await open(tester, sounds);
          await expectShot(file);
        });
      });
    }
  }
}
