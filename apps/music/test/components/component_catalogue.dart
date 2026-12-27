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
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:music/components/activity_grid.dart';
import 'package:music/components/buttons.dart';
import 'package:music/components/cards.dart';
import 'package:music/components/chips.dart';
import 'package:music/components/choice_menu.dart';
import 'package:music/components/discord_invitation.dart';
import 'package:music/components/message_dialog.dart';
import 'package:music/components/ranking.dart';
import 'package:music/components/opening_staff.dart';
import 'package:music/components/piece_card.dart';
import 'package:music/components/score_bar.dart';
import 'package:music/components/segmented_tabs.dart';
import 'package:music/components/side_panel.dart';
import 'package:music/components/state_panels.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/state/community_invite.dart';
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
          _Section('ChoiceMenu', [
            ChoiceMenu(
              semanticLabel: 'Choisir une saison',
              selected: 0,
              onSelected: (_) {},
              choices: const [
                (value: 0, label: 'Saison en cours', detail: 'encore 9 jours'),
                (value: 1, label: 'Saison du 2 nov.', detail: null),
              ],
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
          _Section('Podium, StandingCard, ActivityGrid', [
            SizedBox(
              width: context.metrics.compact ? 300 : 460,
              height: context.metrics.compact ? 198 : 380,
              child: Podium(
                semanticLabel: 'Les trois premiers de la saison',
                places: [
                  for (final (rank, name, value) in const [
                    ('1er', 'Mirabelle', '24,6 pts'),
                    ('2e', 'Noam', '23,9 pts'),
                    ('3e', 'Inès', '22,4 pts'),
                  ])
                    (
                      rank: rank,
                      name: name,
                      value: value,
                      onTap: null,
                      tapHint: null,
                    ),
                ],
              ),
            ),
            const SizedBox(
              width: 372,
              child: StandingCard(
                title: '34e sur 212',
                subtitle: 'Classement de la saison, jeu libre',
                hint: 'Voir les classements',
                onTap: _nothing,
              ),
            ),
            SizedBox(
              width: 260,
              child: ActivityGrid(
                semanticLabel: 'Jours joués',
                weeks: [
                  for (var week = 0; week < 12; week++)
                    [
                      for (var day = 0; day < 7; day++)
                        week == 11 && day > 3
                            ? null
                            : (sessions: (week * 7 + day * 5) % 4, tooltip: ''),
                    ],
                ],
              ),
            ),
          ]),
          const Card(
            child: Column(
              children: [
                RankRow(
                  rank: 4,
                  name: 'Tom',
                  initialOf: 'Tom',
                  detail: '19 morceaux',
                  value: '21,8 pts',
                  minHeight: 52,
                  onTap: _nothing,
                ),
                RankRow(
                  rank: 5,
                  name: 'Camille (toi)',
                  initialOf: 'Camille',
                  detail: '16 morceaux',
                  value: '21,1 pts',
                  minHeight: 52,
                  isPlayer: true,
                ),
                RankRow(
                  rank: 6,
                  name: 'Anonyme',
                  detail: '13 morceaux',
                  value: '18,8 pts',
                  minHeight: 52,
                ),
              ],
            ),
          ),
          const _Invitations(),
          const SizedBox(
            height: 160,
            child: SidePanel(title: 'Profil', child: Text('SidePanel')),
          ),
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

/// The invitations read the flag and the language of the app.
class _Invitations extends StatefulWidget {
  const _Invitations();

  @override
  State<_Invitations> createState() => _InvitationsState();
}

class _InvitationsState extends State<_Invitations> {
  final _container = ProviderContainer(
    overrides: [
      communityInviteEnabledProvider.overrideWithValue(true),
      openCommunityProvider.overrideWithValue(_nothing),
    ],
  );

  @override
  void dispose() {
    _container.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => UncontrolledProviderScope(
    container: _container,
    child: Localizations.override(
      context: context,
      locale: const Locale('fr'),
      delegates: AppLocalizations.localizationsDelegates,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Gaps.xl,
        children: [
          const DiscordInvitation.community(),
          // Drawn for a phone only, as the reminder is for larger screens.
          if (context.metrics.compact)
            const Row(
              spacing: Gaps.lg,
              children: [
                SizedBox(width: 300, child: DiscordInvitation.communityCard()),
                DiscordInvitation.homeHeader(),
              ],
            )
          else
            const DiscordInvitation.home(),
          const DiscordInvitation.help(),
        ],
      ),
    ),
  );
}
