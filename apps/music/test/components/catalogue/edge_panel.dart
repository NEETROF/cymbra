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
import 'package:music/components/choice_card.dart';
import 'package:music/components/edge_panel.dart';
import 'package:music/components/kit_piece_row.dart';
import 'package:music/components/setting_controls.dart';
import 'package:music/painters/kit_piece_picture.dart';
import 'package:music/theme/cymbra_metrics.dart';

import 'catalogue_entry.dart';

final edgePanelSamples = CatalogueEntry('edge_panel', (context) {
  final compact = context.metrics.compact;
  return [
    CatalogueSection(
      'EdgePanel, SettingBlock, SettingRow, ChoiceCard, KitPieceRow',
      [
        SizedBox(
          width: compact ? 320 : 432,
          height: compact ? 440 : 660,
          child: DefaultTabController(
            length: 3,
            child: Builder(
              builder: (context) => EdgePanel(
                semanticLabel: 'Réglages',
                header: EdgePanelTabs(
                  controller: DefaultTabController.of(context),
                  labels: const ['Jouer', 'Affichage', 'Son'],
                  close: const IconButton(
                    tooltip: 'Fermer',
                    onPressed: nothing,
                    icon: Icon(Icons.close),
                  ),
                ),
                footer: FilledButton.icon(
                  onPressed: nothing,
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Reprendre'),
                ),
                child: const _Settings(),
              ),
            ),
          ),
        ),
        SizedBox(
          width: compact ? 320 : 432,
          height: compact ? 440 : 660,
          child: const EdgePanel(
            semanticLabel: 'Sortie audio',
            header: EdgePanelTitle(
              title: 'Sortie audio',
              back: IconButton(
                tooltip: 'Retour',
                onPressed: nothing,
                icon: Icon(Icons.arrow_back),
              ),
            ),
            child: _Choices(),
          ),
        ),
      ],
    ),
  ];
});

class _Settings extends StatelessWidget {
  const _Settings();

  @override
  Widget build(BuildContext context) => EdgePanelBlocks([
    SettingBlock(
      title: 'Jouer avec',
      child: SettingSegments(
        values: const ['Deux mains', 'Main gauche', 'Main droite'],
        selected: 'Deux mains',
        labelOf: (value) => value,
        onSelected: _choose,
      ),
    ),
    SettingSlider(
      title: 'Vitesse',
      detail: '72 battements par minute',
      valueText: '100 %',
      value: 1,
      min: .25,
      max: 2,
      divisions: 35,
      onChanged: _slide,
      startLabel: '25 %',
      endLabel: '200 %',
      mark: 1,
    ),
    const SettingSwitch(title: 'Métronome', value: true, onChanged: ignore),
    const SettingSwitch(
      title: 'Mon piano a son propre son',
      value: false,
      onChanged: null,
    ),
    const SettingRow(
      icon: Icons.piano,
      label: 'Clavier',
      value: 'Connecté',
      connected: true,
      onTap: nothing,
    ),
  ]);
}

class _Choices extends StatelessWidget {
  const _Choices();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: Gaps.sm,
    children: [
      const ChoiceCard(
        icon: Icons.volume_up,
        title: 'Haut-parleurs',
        detail: 'Sans retard',
        selected: false,
        onTap: nothing,
      ),
      const ChoiceCard(
        icon: Icons.headphones,
        title: 'Casque sans fil',
        detail: 'Le son arrive en retard',
        selected: true,
        onTap: nothing,
      ),
      const AdviceCard(
        text: 'Un casque sans fil décale le son.',
        action: 'Régler le retard à 200 ms',
        onAction: nothing,
      ),
      for (final (shape, label, checked) in const [
        (KitPieceShape.hiHat, 'Charley', true),
        (KitPieceShape.drum, 'Caisse claire', false),
      ])
        KitPieceRow(
          shape: shape,
          label: label,
          checked: checked,
          onToggle: nothing,
          onlyLabel: 'Seule',
          onlySemanticLabel: '$label seule',
          onOnly: nothing,
        ),
      const PanelLink(label: 'Tout le kit', onPressed: nothing),
    ],
  );
}

void _choose(String _) {}
void _slide(double _) {}
