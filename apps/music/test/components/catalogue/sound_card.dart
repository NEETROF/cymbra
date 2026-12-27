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
import 'package:music/components/action_menu.dart';
import 'package:music/components/sound_card.dart';
import 'package:music/painters/sound_picture_painter.dart';
import 'package:music/theme/cymbra_metrics.dart';

import 'catalogue_entry.dart';

final soundCardSamples = CatalogueEntry(
  'sound_card',
  (context) => [
    CatalogueSection(
      'SoundCard with SoundChoice, UnlockButton, MissingPoints; '
      'AddSoundTile',
      [
        _card(
          context,
          model: SoundModel.felt,
          selected: true,
          footer: const SoundChoice(
            selected: true,
            label: 'Choisi',
            semanticLabel: '',
            onChoose: nothing,
            menu: ActionMenuButton(
              label: 'Autres actions',
              actions: [],
              filled: false,
            ),
          ),
        ),
        _card(
          context,
          model: SoundModel.jazzKit,
          footer: const SoundChoice(
            selected: false,
            label: 'Choisir',
            semanticLabel: 'Choisir',
            onChoose: nothing,
            menu: ActionMenuButton(label: 'Autres actions', actions: []),
          ),
        ),
        _card(
          context,
          model: SoundModel.harpsichord,
          footer: const UnlockButton(
            label: '80 points',
            semanticLabel: '80 points',
            onPressed: nothing,
          ),
        ),
        _card(
          context,
          model: SoundModel.organ,
          footer: const MissingPoints(label: 'Encore 60 points', progress: .7),
        ),
        SizedBox(
          width: context.metrics.compact ? 164 : 260,
          height: 208,
          child: const AddSoundTile(
            label: 'Ajouter un son',
            detail: 'Un fichier .sf2 à toi',
            onPressed: nothing,
          ),
        ),
      ],
    ),
  ],
);

Widget _card(
  BuildContext context, {
  required SoundModel model,
  required Widget footer,
  bool selected = false,
}) {
  final compact = context.metrics.compact;
  return SizedBox(
    width: compact ? 164 : 260,
    height: compact ? 208 : 232,
    child: SoundCard(
      picture: soundPicturePainter(model, octaves: compact ? 1 : 2),
      name: 'Piano feutré',
      detail: 'Ajouté par toi',
      selected: selected,
      listen: SoundListenButton(
        label: 'Écouter',
        playing: selected,
        onPressed: nothing,
      ),
      footer: footer,
    ),
  );
}
