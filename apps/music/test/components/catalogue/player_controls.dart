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
import 'package:music/components/player_controls.dart';
import 'package:music/theme/cymbra_metrics.dart';
import 'package:music/theme/cymbra_tokens.dart';

import 'catalogue_entry.dart';

final playerControlsSamples = CatalogueEntry('player_controls', (context) {
  final compact = context.metrics.compact;
  return [
    CatalogueSection(
      'PlayPauseButton, SpeedStepper, BarToggle, ViewSwitch, ColorToggle, ColorLegend',
      [
        for (final playing in const [false, true])
          PlayPauseButton(playing: playing, label: 'Lecture', onTap: nothing),
        const SpeedStepper(
          speedText: '100 %',
          bpm: 72,
          bpmLabel: '72 battements par minute',
          slowerLabel: 'Ralentir',
          fasterLabel: 'Accélérer',
          onSlower: nothing,
          onFaster: nothing,
        ),
        for (final on in const [true, false])
          BarToggle(
            icon: Icons.hourglass_top,
            label: 'M’attendre',
            showLabel: !compact,
            value: on,
            onTap: nothing,
          ),
        ViewSwitch(
          values: const ['Cascade', 'Portée', 'Partition'],
          selected: 'Cascade',
          labelOf: (view) => view,
          iconOf: (view) => switch (view) {
            'Cascade' => Icons.waterfall_chart,
            'Portée' => Icons.music_note,
            _ => Icons.article,
          },
          iconsOnly: compact,
          onSelected: _choose,
        ),
        for (final (label, on) in const [
          ('Main gauche', true),
          ('Main droite', false),
        ])
          ColorToggle(
            color: context.tokens.leftHand,
            label: label,
            value: on,
            onTap: nothing,
          ),
        StatusDot(color: context.tokens.success),
        ColorLegend(
          entries: [
            (context.tokens.rightHand, 'Mains'),
            (context.tokens.leftHand, 'Pied'),
          ],
        ),
      ],
    ),
  ];
});

void _choose(String _) {}
