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

import 'package:music/components/sound_hero.dart';
import 'package:music/painters/kit_stage_painter.dart';
import 'package:music/painters/sound_picture_painter.dart';

import 'catalogue_entry.dart';

final soundHeroSamples = CatalogueEntry(
  'sound_hero',
  (context) => [
    CatalogueSection('SoundHero with KeyboardStage, then KitStage', [
      SoundHero(
        caption: 'Tu joues avec',
        name: 'Piano droit',
        detail: 'Upright Piano KW · CC0',
        listenLabel: 'Écouter',
        playing: false,
        onListen: nothing,
        hint: 'Touche le clavier pour l’essayer',
        stage: KeyboardStage(
          model: SoundModel.upright,
          label: 'Clavier',
          sounding: const {60, 64, 67},
          onPress: (_) {},
          onRelease: (_) {},
        ),
      ),
      SoundHero(
        caption: 'Tu joues avec',
        name: 'Kit standard',
        detail: 'FluidR3 Drums · MIT',
        listenLabel: 'Arrêter',
        playing: true,
        onListen: nothing,
        hint: 'Touche une pièce pour l’essayer',
        stage: KitStage(
          names: const {
            StagePiece.hiHat: 'Charley',
            StagePiece.crash: 'Crash',
            StagePiece.kick: 'Grosse caisse',
            StagePiece.snare: 'Caisse claire',
          },
          hitLabel: (name) => name,
          sounding: const {38},
          onPress: (_) {},
          onRelease: (_) {},
        ),
      ),
    ]),
  ],
);
