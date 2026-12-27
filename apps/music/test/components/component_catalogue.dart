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
import 'package:music/components/account_form.dart';
import 'package:music/components/buttons.dart';
import 'package:music/components/cards.dart';
import 'package:music/components/chips.dart';
import 'package:music/components/form_dialog.dart';
import 'package:music/components/invitation_card.dart';
import 'package:music/components/labelled_field.dart';
import 'package:music/components/list_card.dart';
import 'package:music/components/list_detail.dart';
import 'package:music/components/message_dialog.dart';
import 'package:music/components/page_frame.dart';
import 'package:music/components/provider_mark.dart';
import 'package:music/components/quiet_buttons.dart';
import 'package:music/components/opening_staff.dart';
import 'package:music/components/piece_card.dart';
import 'package:music/components/score_bar.dart';
import 'package:music/components/segmented_tabs.dart';
import 'package:music/components/side_list.dart';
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
          _Section('PieceCard with a DiscButton, OpeningStaff', [
            for (final (drums, notes) in const [
              (false, '1 G2 1 3/4 D5/4 G4/8 A4/8 B4/8 C5/8 | D5/4 G4/4 G4/4'),
              (
                true,
                '1 P 0 4/4 G5x/8 G5x/8 C5+G5x/8 G5x/8 G5x/8 G5x/8 C5+G5x/8 '
                    'G5o/8 & F4/4 r/4 F4/4 r/4',
              ),
            ])
              SizedBox(
                width: context.metrics.compact ? 368 : 247,
                height: PieceCard.heightOf(context),
                child: PieceCard(
                  openingNotes: notes,
                  drums: drums,
                  title: drums ? 'Rock basique' : 'Menuet en sol',
                  subtitle: drums ? 'Cymbra' : 'Christian Petzold',
                  level: drums ? 1 : 2,
                  levelLabel: drums ? 'Débutant' : 'Intermédiaire',
                  selected: drums,
                  onPressed: _nothing,
                  corner: DiscButton(
                    icon: Icons.play_arrow,
                    label: 'Écouter un extrait',
                    onPressed: _nothing,
                    behind: drums ? context.tokens.raised : null,
                  ),
                ),
              ),
            const _Sized(
              OpeningStaff(
                openingNotes: null,
                drums: false,
                timeSignature: '4/4',
              ),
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
          ..._settings(context),
        ],
      ),
    ),
  );

  /// The settings and account pages.
  List<Widget> _settings(BuildContext context) => [
    _Section('ListCard and its rows, ListNote', [
      SizedBox(
        width: 600,
        child: ListCard(
          title: 'Réglages',
          children: [
            ListChoiceRow(
              label: 'Thème',
              values: const ['Comme l’appareil', 'Clair', 'Sombre'],
              selected: 'Clair',
              labelOf: (value) => value,
              onSelected: (_) {},
            ),
            const ListRow(
              icon: Icons.link,
              label: 'Moyens de connexion',
              value: 'Google',
              onTap: _nothing,
            ),
            const ListSwitchRow(
              label: 'Profil public',
              hint: 'Les autres joueurs connectés voient ton nom.',
              value: true,
              onChanged: _ignore,
            ),
            const ListActionRow(
              mark: ProviderMark.google(size: 28),
              name: 'Google',
              state: 'Relié le 12 mars 2026',
              action: RowButton(
                label: 'Retirer',
                onPressed: _nothing,
                outlined: true,
              ),
            ),
            const ListActionRow(
              mark: ProviderMark.icon(Icons.apple, size: 28),
              name: 'Apple',
              state: 'Pas relié',
              action: RowButton(label: 'Relier', onPressed: _nothing),
            ),
            const ListCreditRow(
              name: 'Piano droit Kawai',
              author: 'FreePats',
              licence: 'CC0',
            ),
          ],
        ),
      ),
      const ListNote('Les autres sons portent leur crédit dans la page Sons.'),
    ]),
    const InvitationCard(
      title: 'Tu joues sans compte',
      text: 'Avec un compte, tes prochains scores te suivent.',
      action: FilledButton(onPressed: _nothing, child: Text('Se connecter')),
    ),
    const _Section('QuietDangerButton', [
      QuietDangerButton(
        label: 'Supprimer mon compte',
        icon: Icons.delete_outline,
        onPressed: _nothing,
      ),
    ]),
    SizedBox(
      height: 240,
      child: PageFrame(
        title: 'PageFrame, SideListLayout',
        child: SideListLayout(
          values: const ['Apparence', 'Mon compte'],
          selected: 'Apparence',
          labelOf: (value) => value,
          iconOf: (_) => Icons.palette,
          onSelected: (_) {},
          child: const ListNote('Le contenu du groupe'),
        ),
      ),
    ),
    SizedBox(
      height: 200,
      child: ListDetail(
        count: 2,
        selected: 1,
        nameOf: (index) => const ['midir', 'Bravura'][index],
        valueOf: (_) => '1 licence',
        onSelected: (_) {},
        title: 'Bravura',
        texts: const [
          (heading: 'SIL Open Font License 1.1', body: 'Le texte.'),
        ],
      ),
    ),
    Container(
      height: context.metrics.compact ? 380 : 480,
      color: context.tokens.scrim,
      child: Center(
        child: FormDialog(
          title: 'Ta date de naissance',
          text: 'Elle sert une seule fois.',
          content: PickerField(
            label: 'Mois',
            values: const ['mars'],
            selected: 'mars',
            labelOf: (value) => value,
            onSelected: (_) {},
          ),
          error: 'Le serveur ne répond pas.',
          actions: const [
            OutlinedButton(onPressed: _nothing, child: Text('Annuler')),
            FilledButton(onPressed: _nothing, child: Text('Continuer')),
          ],
        ),
      ),
    ),
    const SizedBox(height: 580, child: _Form()),
  ];
}

class _Form extends StatefulWidget {
  const _Form();

  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AccountForm(
    title: 'Ajouter un mot de passe',
    fields: [
      LabelledField(label: 'E-mail', controller: _controller),
      LabelledField(
        label: 'Mot de passe',
        hint: '12 caractères au moins',
        error: 'Trop court',
        controller: _controller,
        obscure: true,
      ),
    ],
    action: const FilledButton(
      onPressed: _nothing,
      child: Text('Recevoir le code'),
    ),
    note: 'On t’envoie un code pour vérifier ton adresse.',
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
