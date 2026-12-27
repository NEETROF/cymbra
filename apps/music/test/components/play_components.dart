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
import 'package:music/components/countdown_figure.dart';
import 'package:music/components/edge_panel.dart';
import 'package:music/components/input_card.dart';
import 'package:music/components/kit_piece_row.dart';
import 'package:music/components/measure_bar.dart';
import 'package:music/components/opening_message.dart';
import 'package:music/components/player_controls.dart';
import 'package:music/components/score_sheet.dart';
import 'package:music/components/setting_controls.dart';
import 'package:music/components/sheet_loading.dart';
import 'package:music/components/tour_step.dart';
import 'package:music/painters/kit_piece_picture.dart';
import 'package:music/theme/cymbra_metrics.dart';
import 'package:music/theme/cymbra_tokens.dart';

/// The components of the play screen and of its settings, for the catalogue.
class PlayComponents extends StatelessWidget {
  const PlayComponents({super.key});

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return Wrap(
      spacing: Gaps.xl,
      runSpacing: Gaps.xl,
      children: [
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
                    onPressed: _nothing,
                    icon: Icon(Icons.close),
                  ),
                ),
                footer: FilledButton.icon(
                  onPressed: _nothing,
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
                onPressed: _nothing,
                icon: Icon(Icons.arrow_back),
              ),
            ),
            child: _Choices(),
          ),
        ),
        const OpeningMessage(
          title: 'Joue Do#\npour commencer',
          text: 'Ou touche le bouton lecture, en haut.',
          best: (label: 'Ton meilleur score', value: '45 %', fraction: .45),
          actions: [
            ElevatedButton(
              onPressed: _nothing,
              child: Text('Modifier les réglages'),
            ),
          ],
        ),
        const OpeningMessage(
          title: 'Frappe pour commencer',
          text: 'Crash et grosse caisse ensemble, ou touche lecture.',
          onCard: true,
          actions: [
            ElevatedButton(
              onPressed: _nothing,
              child: Text('Modifier les réglages'),
            ),
          ],
        ),
        const SizedBox(
          width: 640,
          height: 420,
          child: TickerMode(
            enabled: false,
            child: SheetLoading(title: 'La partition arrive'),
          ),
        ),
        const SizedBox(
          width: 640,
          height: 340,
          child: TourStep(
            target: Rect.fromLTWH(420, 14, 160, 44),
            title: 'Change de vue',
            text: 'La même musique, trois façons de la lire.',
            progress: '3 sur 5',
            next: 'Suivant',
            onNext: _nothing,
            skip: 'Passer la visite',
            onSkip: _nothing,
          ),
        ),
        const SizedBox(
          width: 280,
          height: 280,
          child: Center(child: CountdownFigure(label: '3')),
        ),
        SizedBox(
          width: compact ? 860 : 1300,
          height: compact ? 250 : 560,
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Gaps.xl,
            children: [
              Expanded(
                child: InputCard(
                  microphone: false,
                  title: 'Par un câble',
                  kind: 'Piano numérique ou clavier',
                  text: 'Relié en USB à cet appareil.',
                  status: 'Aucun clavier relié',
                  selected: false,
                  onTap: _nothing,
                ),
              ),
              Expanded(
                child: InputCard(
                  microphone: true,
                  title: 'Par le micro',
                  kind: 'Piano acoustique',
                  text: 'Pose l’appareil près du piano.',
                  status: 'Délai à mesurer, une seule fois',
                  selected: true,
                  onTap: _nothing,
                ),
              ),
            ],
          ),
        ),
        const _PlayerBarParts(),
        const SizedBox(
          width: 640,
          child: Column(
            spacing: Gaps.sm,
            children: [
              MicrophoneCard(
                icon: Icons.mic_rounded,
                title: 'Micro intégré',
                detail: 'Conseillé',
                selected: true,
                onTap: _nothing,
              ),
              MicrophoneCard(
                icon: Icons.headphones_rounded,
                title: 'Micro sans fil',
                detail: 'Trop lent pour être utilisé',
                selected: false,
                onTap: null,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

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
    const SettingSwitch(title: 'Métronome', value: true, onChanged: _ignore),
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
      onTap: _nothing,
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
        onTap: _nothing,
      ),
      const ChoiceCard(
        icon: Icons.headphones,
        title: 'Casque sans fil',
        detail: 'Le son arrive en retard',
        selected: true,
        onTap: _nothing,
      ),
      const AdviceCard(
        text: 'Un casque sans fil décale le son.',
        action: 'Régler le retard à 200 ms',
        onAction: _nothing,
      ),
      for (final (shape, label, checked) in const [
        (KitPieceShape.hiHat, 'Charley', true),
        (KitPieceShape.drum, 'Caisse claire', false),
      ])
        KitPieceRow(
          shape: shape,
          label: label,
          checked: checked,
          onToggle: _nothing,
          onlyLabel: 'Seule',
          onlySemanticLabel: '$label seule',
          onOnly: _nothing,
        ),
      const PanelLink(label: 'Tout le kit', onPressed: _nothing),
    ],
  );
}

class _PlayerBarParts extends StatelessWidget {
  const _PlayerBarParts();

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return SizedBox(
      width: 860,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Gaps.lg,
        children: [
          Wrap(
            spacing: Gaps.md,
            runSpacing: Gaps.md,
            children: [
              for (final playing in const [false, true])
                PlayPauseButton(
                  playing: playing,
                  label: 'Lecture',
                  onTap: _nothing,
                ),
              const SpeedStepper(
                speedText: '100 %',
                bpm: 72,
                bpmLabel: '72 battements par minute',
                slowerLabel: 'Ralentir',
                fasterLabel: 'Accélérer',
                onSlower: _nothing,
                onFaster: _nothing,
              ),
              for (final on in const [true, false])
                BarToggle(
                  icon: Icons.hourglass_top,
                  label: 'M’attendre',
                  showLabel: !compact,
                  value: on,
                  onTap: _nothing,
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
                  onTap: _nothing,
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
          MeasureBar(
            notes: [for (var i = 0; i < 40; i++) 4 + i * 7 % 17],
            current: 6,
            fraction: .5,
            range: const (4, 20),
            onRange: _pass,
            label: 'Mesures',
          ),
          for (final dark in [false, true])
            SizedBox(
              height: 72,
              child: ScoreSheet(
                dark: dark,
                child: const Center(child: Text('La partition')),
              ),
            ),
          const MeasureBar(
            notes: [1, 1, 1, 1, 1, 1, 1, 1],
            numbered: true,
            current: 2,
            fraction: .5,
            label: 'Mesures',
          ),
        ],
      ),
    );
  }
}

void _nothing() {}
void _pass(int _, int _) {}
void _ignore(bool _) {}
void _choose(String _) {}
void _slide(double _) {}
