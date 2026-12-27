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
import 'package:music/components/buttons.dart';
import 'package:music/components/cards.dart';
import 'package:music/components/chips.dart';
import 'package:music/components/form_choices.dart';
import 'package:music/components/message_dialog.dart';
import 'package:music/components/paper_prompt.dart';
import 'package:music/components/score_bar.dart';
import 'package:music/components/score_file_row.dart';
import 'package:music/components/score_sheet.dart';
import 'package:music/components/segmented_tabs.dart';
import 'package:music/components/state_panels.dart';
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
          _Section('SegmentedChoice, ChoiceTile, AgreementCheck, FormAction', [
            _FormColumn([
              FormSection(
                title: 'Son niveau',
                child: SegmentedChoice(
                  values: const ['Débutant', 'Intermédiaire', 'Avancé'],
                  selected: 'Débutant',
                  labelOf: (value) => value,
                  onSelected: (_) {},
                ),
              ),
              const FormSection(
                title: 'D’où vient-elle ?',
                child: Column(
                  children: [
                    ChoiceTile(
                      title: 'Pour mon usage personnel',
                      text: 'Privée pour toujours, jamais partagée.',
                      selected: true,
                      onPressed: _nothing,
                    ),
                    ChoiceTile(
                      title: 'J’en suis l’auteur',
                      text: 'Tu pourras la proposer au catalogue.',
                      selected: false,
                      onPressed: _nothing,
                    ),
                  ],
                ),
              ),
              const AgreementCheck(
                text: 'Je certifie que c’est exact.',
                checked: true,
                onChanged: _ignore,
              ),
            ]),
            const _FormColumn([
              FormAction(
                label: 'Ajouter à mes partitions',
                icon: Icons.add,
                onPressed: _nothing,
              ),
              FormAction(
                label: 'Ajouter les 5 partitions',
                icon: Icons.add,
                onPressed: _nothing,
                warning: 'Tu peux encore en ajouter 2 pour l’instant.',
              ),
              FormAction(
                label: 'Ajouter à mes partitions',
                icon: Icons.add,
                onPressed: null,
                error: 'La partition n’a pas été ajoutée. Réessaie.',
              ),
              FormAction(
                label: '',
                icon: Icons.add,
                onPressed: null,
                progress: (label: 'Ajout de 2 sur 5', value: .4),
              ),
            ]),
          ]),
          _Section('ScoreFileRow, RowOutcome', [
            SizedBox(
              width: 560,
              height: context.metrics.compact ? 74 : 143,
              child: ScoreFileRow(
                title: 'Valse du dimanche',
                text: 'valse-du-dimanche.mxl',
                trailing: RowOutcome(
                  label: 'Ajoutée',
                  icon: Icons.check_circle,
                  color: context.tokens.success,
                ),
              ),
            ),
          ]),
          _Section('PaperPrompt, ScoreSheet, SheetField, ListenButton', [
            for (final sheet in const [
              PaperPrompt(
                icon: Icons.error_outline,
                refused: true,
                title: 'Fichier illisible',
                subject: 'valse.mxl',
                text: 'ne s’ouvre pas.',
                actionLabel: 'Un autre fichier',
                onAction: _nothing,
                tip: 'Vérifie le fichier, ou exporte-le à nouveau.',
              ),
              ScoreSheet(
                title: SheetTitle('Valse du dimanche'),
                subtitle: SheetField(
                  label: 'Compositeur (facultatif)',
                  quiet: true,
                  onChanged: _type,
                ),
                action: ListenButton(
                  playing: false,
                  tooltip: 'Écouter',
                  onPressed: _nothing,
                ),
                music: SizedBox(),
                facts: [('Mesures', '32'), ('Armure', '1 dièse')],
              ),
            ])
              SizedBox(
                width: context.metrics.compact ? 430 : 660,
                height: context.metrics.compact ? 330 : 560,
                child: sheet,
              ),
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
        ],
      ),
    ),
  );
}

const _inside = EdgeInsets.all(Gaps.xl);
void _nothing() {}
void _ignore(bool _) {}
void _type(String _) {}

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

class _FormColumn extends StatelessWidget {
  const _FormColumn(this.children);
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: context.metrics.compact ? 356 : 440,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Gaps.lg,
      children: children,
    ),
  );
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
