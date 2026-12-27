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
import 'package:music/components/buttons.dart';
import 'package:music/components/cards.dart';
import 'package:music/components/chips.dart';
import 'package:music/components/form_window.dart';
import 'package:music/components/message_dialog.dart';
import 'package:music/components/picture_window.dart';
import 'package:music/components/points.dart';
import 'package:music/components/score_bar.dart';
import 'package:music/components/segmented_tabs.dart';
import 'package:music/components/sound_card.dart';
import 'package:music/components/sound_hero.dart';
import 'package:music/components/state_panels.dart';
import 'package:music/components/window_blocks.dart';
import 'package:music/painters/kit_stage_painter.dart';
import 'package:music/painters/sound_picture_painter.dart';
import 'package:music/theme/app_theme.dart';
import 'package:music/theme/cymbra_metrics.dart';
import 'package:music/theme/cymbra_tokens.dart';
import 'package:music/theme/cymbra_type.dart';

/// Every shared component of the redesign, in its states.
///
/// Look here before drawing an element for a new screen. A new component joins
/// this page and its golden images. To browse it in a window:
/// `flutter run -t test/demo/component_catalogue_main.dart -d macos`.
///
/// It lives with the tests, so the app never ships it. The texts are samples
/// taken from the drawings.
class ComponentCatalogue extends StatelessWidget {
  const ComponentCatalogue({super.key});

  @override
  Widget build(BuildContext context) => Material(
    color: context.tokens.background,
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(Gaps.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Gaps.xl,
        children: [
          Text('Laque et ivoire', style: context.type.title(TitleSize.s42)),
          _Section('Buttons, from the theme: main, secondary, neutral, quiet', [
            FilledButton.icon(
              onPressed: _nothing,
              icon: const Icon(Icons.play_arrow),
              label: const Text('Reprendre'),
            ),
            const ElevatedButton(onPressed: _nothing, child: Text('Continuer')),
            const OutlinedButton(
              onPressed: _nothing,
              child: Text('Toute la pièce'),
            ),
            const TextButton(onPressed: _nothing, child: Text('Tout effacer')),
            const FilledButton(onPressed: null, child: Text('Indisponible')),
          ]),
          const _Section('Button sizes, DangerButton', [
            ButtonScale(
              size: ButtonSize.small,
              child: FilledButton(onPressed: _nothing, child: Text('Petit')),
            ),
            ButtonScale(
              size: ButtonSize.large,
              child: FilledButton(onPressed: _nothing, child: Text('Grand')),
            ),
            DangerButton(label: 'Supprimer', onPressed: _nothing),
          ]),
          _Section('SegmentedTabs, on the page and on a card', [
            SegmentedTabs(
              values: const ['Tout', 'Mes partitions'],
              selected: 'Tout',
              labelOf: (value) => value,
              onSelected: (_) {},
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(Gaps.lg),
                child: SegmentedTabs(
                  values: const ['Comme l’appareil', 'Clair', 'Sombre'],
                  selected: 'Clair',
                  labelOf: (value) => value,
                  onSelected: (_) {},
                  onCard: true,
                ),
              ),
            ),
          ]),
          const _Section('TabBar, from the theme', [
            SizedBox(
              width: 420,
              child: DefaultTabController(
                length: 3,
                child: TabBar(
                  tabs: [
                    Tab(text: 'Jouer'),
                    Tab(text: 'Affichage'),
                    Tab(text: 'Son'),
                  ],
                ),
              ),
            ),
          ]),
          const _Section('FilterPill, OptionChip, StatusChip', [
            FilterPill(
              label: 'Intermédiaire',
              selected: true,
              onPressed: _nothing,
              trailing: Icons.close,
            ),
            FilterPill(
              label: 'Rythme',
              selected: false,
              onPressed: _nothing,
              trailing: Icons.expand_more,
            ),
            FilterPill(
              label: 'Mis de côté',
              selected: false,
              onPressed: _nothing,
              count: 4,
            ),
            OptionChip(
              label: 'Intermédiaire',
              selected: true,
              onPressed: _nothing,
            ),
            OptionChip(label: 'Avancé', selected: false, onPressed: _nothing),
            StatusChip(label: 'Hors connexion', icon: Icons.wifi_off),
            StatusChip(
              label: 'Piano connecté',
              icon: Icons.usb,
              tone: StatusTone.success,
            ),
          ]),
          const _Section('Switch, from the theme', [
            Switch(value: true, onChanged: _ignore),
            Switch(value: false, onChanged: _ignore),
          ]),
          _Section('Card, PaperSurface, EmptySlot, ScoreBar, progress', [
            const _Sized(
              Card(
                child: Padding(padding: _inside, child: _Bars()),
              ),
            ),
            const _Sized(PaperSurface(padding: _inside, child: _Bars())),
            const _Sized(EmptySlot(label: 'Place libre')),
          ]),
          const NoticeBanner(
            title: 'Le catalogue ne répond pas',
            text: 'Le souci vient de chez nous, pas de ta connexion.',
            icon: Icons.cloud_off,
            action: ElevatedButton(
              onPressed: _nothing,
              child: Text('Réessayer'),
            ),
          ),
          SizedBox(
            height: context.metrics.compact ? 230 : 420,
            child: const EmptyState(
              title: 'Tes partitions s’affichent ici',
              text:
                  'Garde un morceau du catalogue avec le cœur, '
                  'ou ajoute ton propre fichier.',
              actions: [
                FilledButton(
                  onPressed: _nothing,
                  child: Text('Voir le catalogue'),
                ),
                ElevatedButton(
                  onPressed: _nothing,
                  child: Text('Ajouter une partition'),
                ),
              ],
            ),
          ),
          ColoredBox(
            color: context.tokens.scrim,
            child: const Center(
              child: MessageDialog(
                title: 'Supprimer ton compte ?',
                text:
                    'Tes scores, tes points, tes badges et tes partitions '
                    'importées seront effacés pour toujours.',
                note: 'On te demandera de te reconnecter avec Google.',
                actions: [
                  OutlinedButton(
                    onPressed: _nothing,
                    child: Text('Garder mon compte'),
                  ),
                  DangerButton(
                    label: 'Supprimer mon compte',
                    onPressed: _nothing,
                  ),
                ],
              ),
            ),
          ),
          const _Sounds(),
          const _Windows(),
        ],
      ),
    ),
  );
}

const _inside = EdgeInsets.all(Gaps.xl);
void _nothing() {}
void _ignore(bool _) {}

class _Section extends StatelessWidget {
  const _Section(this.title, this.children);

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: Gaps.sm,
    children: [
      Text(title, style: context.type.muted(TextSize.s14)),
      Wrap(
        spacing: Gaps.md,
        runSpacing: Gaps.md,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: children,
      ),
    ],
  );
}

class _Sized extends StatelessWidget {
  const _Sized(this.child);
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      SizedBox(width: 260, height: 110, child: child);
}

class _Bars extends StatelessWidget {
  const _Bars();

  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
    children: const [
      ScoreBar(value: .45, steps: [.6, .9], semanticLabel: '45 %'),
      ScoreBar(value: .94, semanticLabel: '94 %'),
      LinearProgressIndicator(value: .3, minHeight: 6),
    ],
  );
}

/// The pieces of the Sounds screen.
class _Sounds extends StatelessWidget {
  const _Sounds();

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    Widget card({
      required SoundModel model,
      required Widget footer,
      bool selected = false,
    }) => SizedBox(
      width: compact ? 164 : 260,
      height: compact ? 208 : 232,
      child: SoundCard(
        picture: soundPicturePainter(model, octaves: compact ? 1 : 2),
        name: 'Piano feutré',
        detail: 'Ajouté par toi',
        selected: selected,
        listen: ListenButton(
          label: 'Écouter',
          playing: selected,
          onPressed: _nothing,
        ),
        footer: footer,
      ),
    );
    const menu = ActionMenuButton(label: 'Autres actions', actions: []);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Gaps.xl,
      children: [
        _Section('SoundHero with KeyboardStage, then KitStage', [
          SoundHero(
            caption: 'Tu joues avec',
            name: 'Piano droit',
            detail: 'Upright Piano KW · CC0',
            listenLabel: 'Écouter',
            playing: false,
            onListen: _nothing,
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
            detail: 'Standard Kit · MIT',
            listenLabel: 'Arrêter',
            playing: true,
            onListen: _nothing,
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
        _Section(
          'SoundCard with SoundChoice, UnlockButton, MissingPoints; '
          'AddSoundTile',
          [
            card(
              model: SoundModel.felt,
              selected: true,
              footer: const SoundChoice(
                selected: true,
                label: 'Choisi',
                semanticLabel: '',
                onChoose: _nothing,
                menu: ActionMenuButton(
                  label: 'Autres actions',
                  actions: [],
                  filled: false,
                ),
              ),
            ),
            card(
              model: SoundModel.jazzKit,
              footer: const SoundChoice(
                selected: false,
                label: 'Choisir',
                semanticLabel: 'Choisir',
                onChoose: _nothing,
                menu: menu,
              ),
            ),
            card(
              model: SoundModel.harpsichord,
              footer: const UnlockButton(
                label: '80 points',
                semanticLabel: '80 points',
                onPressed: _nothing,
              ),
            ),
            card(
              model: SoundModel.organ,
              footer: const MissingPoints(
                label: 'Encore 60 points',
                progress: .7,
              ),
            ),
            SizedBox(
              width: compact ? 164 : 260,
              height: 208,
              child: const AddSoundTile(
                label: 'Ajouter un son',
                detail: 'Un fichier .sf2 à toi',
                onPressed: _nothing,
              ),
            ),
          ],
        ),
        _Section('Pictures of sounds', [
          for (final model in SoundModel.values)
            CustomPaint(
              size: const Size(150, 70),
              painter: soundPicturePainter(model),
            ),
        ]),
        const _Section('PointsPill, TitleAction', [
          PointsPill(label: '140 points'),
          TitleAction(
            label: 'Comment gagner des points',
            icon: Icons.chevron_right,
            iconAfter: true,
            onPressed: _nothing,
          ),
        ]),
      ],
    );
  }
}

/// The windows one fills in.
class _Windows extends StatefulWidget {
  const _Windows();

  @override
  State<_Windows> createState() => _WindowsState();
}

class _WindowsState extends State<_Windows> {
  final _text = TextEditingController(text: 'Piano du salon');

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const actions = [
      OutlinedButton(onPressed: _nothing, child: Text('Annuler')),
      FilledButton(onPressed: _nothing, child: Text('Proposer')),
    ];
    return _Section(
      'PictureWindow with PriceBox and QuietAction; FormWindow '
      'with WindowNote, WindowField, WindowChoices, WindowPicker, '
      'WindowCheck, WindowList',
      [
        SizedBox(
          width: 692,
          height: context.metrics.compact ? 332 : 544,
          child: PictureWindow(
            picture: soundPicturePainter(SoundModel.grand),
            title: 'Débloquer le piano à queue ?',
            text: 'Alexander Holm · CC-BY 3.0',
            leading: context.metrics.compact
                ? null
                : const QuietAction(
                    icon: Icons.play_arrow_rounded,
                    label: 'Écouter',
                    onPressed: _nothing,
                  ),
            actions: actions,
            children: const [
              PriceBox(
                price: '120 points',
                balance: 'Tu as 140 points',
                left: 'Il t’en restera 20',
              ),
            ],
          ),
        ),
        FormWindow(
          title: 'Proposer ce son à tous',
          text: 'Un modérateur le vérifie avant qu’il apparaisse dans Sons.',
          width: 660,
          phoneWidth: 732,
          actions: actions,
          side: [
            WindowField(label: 'Son nom', controller: _text),
            WindowPicker(
              label: 'Licence',
              values: const ['En citant l’auteur, CC BY'],
              selected: 'En citant l’auteur, CC BY',
              labelOf: (value) => value,
              onSelected: (_) {},
            ),
            const WindowCheck(
              label: 'J’ai le droit de distribuer ce son.',
              value: true,
              onChanged: _ignore,
            ),
          ],
          children: [
            const WindowNote(
              icon: Icons.error_outline,
              title: 'Refusé : licence non précisée',
              text: 'Avis du modérateur',
              error: true,
            ),
            WindowChoices(
              choices: const [
                (value: 0, label: 'Sans condition', detail: 'CC0'),
                (value: 1, label: 'En citant l’auteur', detail: 'CC BY'),
              ],
              selected: 1,
              onSelected: (_) {},
            ),
            const WindowList(
              lines: [
                (
                  icon: Icons.schedule,
                  title: 'Piano du salon',
                  text: 'En attente d’un modérateur',
                ),
                (
                  icon: Icons.check_circle,
                  title: 'Clavecin de Lyon',
                  text: 'Accepté, disponible pour tous',
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
