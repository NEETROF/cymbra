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
import 'package:music/components/account_offer.dart';
import 'package:music/components/buttons.dart';
import 'package:music/components/cards.dart';
import 'package:music/components/chips.dart';
import 'package:music/components/filter_panel.dart';
import 'package:music/components/form_window.dart';
import 'package:music/components/message_dialog.dart';
import 'package:music/components/opening_staff.dart';
import 'package:music/components/piece_card.dart';
import 'package:music/components/piece_tile.dart';
import 'package:music/components/round_button.dart';
import 'package:music/components/score_bar.dart';
import 'package:music/components/search_field.dart';
import 'package:music/components/segmented_tabs.dart';
import 'package:music/components/short_message.dart';
import 'package:music/components/piece_panel.dart';
import 'package:music/components/state_panels.dart';
import 'package:music/components/window_rows.dart';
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
          const _CatalogueParts(),
        ],
      ),
    ),
  );
}

/// What the catalogue of scores is made of.
class _CatalogueParts extends StatelessWidget {
  const _CatalogueParts();

  static const _notes = '1 G2 1 3/4 D5/4 G4/8 A4/8 B4/8 C5/8 | D5/4 G4/4 G4/4';

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final panel = compact ? const Size(352, 354) : const Size(372, 700);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Gaps.xl,
      children: [
        const _Section('SearchField, RoundButton, PieceMark, ShortMessage', [
          SizedBox(width: 260, child: SearchField(hint: 'Titre, compositeur')),
          RoundButton(
            icon: Icons.library_music_outlined,
            label: 'Mes partitions',
            on: true,
            onPressed: _nothing,
          ),
          RoundButton(icon: Icons.add, label: 'Ajouter', onPressed: _nothing),
          PieceMark(icon: Icons.person, label: 'Pas proposée'),
          PieceMark(
            icon: Icons.schedule,
            label: 'En attente',
            tone: PieceMarkTone.accent,
          ),
          PieceMark(
            icon: Icons.cancel_outlined,
            label: 'Refusée',
            tone: PieceMarkTone.error,
          ),
          ShortMessage(
            text: 'Partition ajoutée à Pour Léa',
            action: 'Annuler',
            onAction: _nothing,
          ),
        ]),
        _Section('PiecePanel, FilterPanel, NamePanel, PieceGhost', [
          for (final child in [
            const PiecePanel(
              openingNotes: _notes,
              drums: false,
              title: 'Menuet en sol',
              subtitle: 'Christian Petzold',
              facts: [
                (label: 'Niveau', value: 'Intermédiaire'),
                (label: 'Tempo', value: 'Modéré'),
              ],
              sideBySide: true,
              secondary: ElevatedButton(
                onPressed: _nothing,
                child: Text('Extrait'),
              ),
              main: FilledButton(onPressed: _nothing, child: Text('Jouer')),
              links: [
                QuietLink(
                  icon: Icons.emoji_events_outlined,
                  label: 'Classement',
                  onPressed: _nothing,
                ),
                QuietLink(
                  icon: Icons.outlined_flag,
                  label: 'Signaler',
                  onPressed: _nothing,
                ),
              ],
            ),
            const FilterPanel(
              title: 'Filtres',
              groups: [
                (
                  label: 'Niveau',
                  answers: [
                    OptionChip(
                      label: 'Débutant',
                      selected: false,
                      onPressed: _nothing,
                    ),
                    OptionChip(
                      label: 'Avancé',
                      selected: true,
                      onPressed: _nothing,
                    ),
                  ],
                ),
              ],
              clear: TextButton(
                onPressed: _nothing,
                child: Text('Tout effacer'),
              ),
              apply: FilledButton(
                onPressed: _nothing,
                child: Text('Voir 412 partitions'),
              ),
              onClose: _nothing,
            ),
            const NamePanel(
              title: 'Compositeur',
              field: SearchField(hint: 'Nom du compositeur', onCard: true),
              onBack: _nothing,
              names: [
                NameLine(
                  name: 'Robert Schumann',
                  match: TextRange(start: 7, end: 10),
                  onTap: _nothing,
                ),
              ],
            ),
            const PieceGhost(panel: true),
          ])
            SizedBox(
              // The filters take the whole width of a phone.
              width: compact && child is FilterPanel ? 730 : panel.width,
              height: panel.height,
              child: child,
            ),
        ]),
        _Section('PieceTile, AccountOffer', [
          SizedBox(
            width: compact ? 242 : 340,
            height: (compact ? 76 : 206) + PieceTile.wordsHeight(context),
            child: const PieceTile(
              openingNotes: _notes,
              drums: false,
              title: 'Menuet en sol',
              subtitle: 'Intermédiaire',
              playLabel: 'Jouer Menuet en sol',
              onPlay: _nothing,
            ),
          ),
          SizedBox(
            width: compact ? 270 : 400,
            height: compact ? 380 : 820,
            child: const AccountOffer(
              drums: false,
              number: '+ de 1 500',
              title: 'partitions de piano avec un compte gratuit',
              text: 'Tes prochains scores te suivent.',
              main: FilledButton(
                onPressed: _nothing,
                child: Text('Créer un compte'),
              ),
              quiet: TextButton(
                onPressed: _nothing,
                child: Text('J’ai déjà un compte'),
              ),
            ),
          ),
        ]),
        ColoredBox(
          color: context.tokens.scrim,
          child: Center(
            child: FormWindow(
              title: 'Ajouter à une collection',
              text: 'Menuet en sol',
              width: 560,
              phoneWidth: 520,
              actions: const [
                OutlinedButton(onPressed: _nothing, child: Text('Annuler')),
                FilledButton(onPressed: _nothing, child: Text('Enregistrer')),
              ],
              children: [
                const WindowRow(
                  icon: Icons.folder_outlined,
                  title: 'Concert de juin',
                  text: '3 partitions',
                  ticked: true,
                  onTap: _nothing,
                ),
                WindowAnswers(
                  answers: const {1: 'Droits d’auteur', 2: 'Autre'},
                  selected: 1,
                  onSelected: (_) {},
                ),
                const WindowFieldError(text: 'Ce nom est déjà pris.'),
              ],
            ),
          ),
        ),
      ],
    );
  }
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
