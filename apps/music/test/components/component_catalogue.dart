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
import 'package:music/components/activity_calendar.dart';
import 'package:music/components/badge_seal.dart';
import 'package:music/components/badge_tile.dart';
import 'package:music/components/big_number.dart';
import 'package:music/components/buttons.dart';
import 'package:music/components/cards.dart';
import 'package:music/components/chips.dart';
import 'package:music/components/day_strip.dart';
import 'package:music/components/floating_notices.dart';
import 'package:music/components/level_bar.dart';
import 'package:music/components/message_dialog.dart';
import 'package:music/components/raised_box.dart';
import 'package:music/components/score_bar.dart';
import 'package:music/components/segmented_tabs.dart';
import 'package:music/components/state_panels.dart';
import 'package:music/components/step_ladder.dart';
import 'package:music/components/streak_flame.dart';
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
          _Section('StreakFlame, DayStrip, BigNumber, LevelBar, RaisedBox', [
            const StreakFlame(
              days: 5,
              semanticLabel: '5 jours d’affilée',
              onPressed: _nothing,
            ),
            const StreakFlame(
              days: 0,
              semanticLabel: 'Pas de série',
              onPressed: _nothing,
            ),
            BigNumber(
              5,
              size: context.metrics.compact
                  ? BigNumberSize.s72
                  : BigNumberSize.s128,
            ),
            const SizedBox(
              width: 420,
              child: DayStrip(
                days: [
                  StripDay(letter: 'S', semanticLabel: 'samedi'),
                  StripDay(
                    letter: 'D',
                    semanticLabel: 'dimanche',
                    state: StripDayState.played,
                  ),
                  StripDay(
                    letter: 'J',
                    semanticLabel: 'jeudi',
                    state: StripDayState.missed,
                    caption: 'manqué',
                  ),
                  StripDay(
                    letter: 'V',
                    semanticLabel: 'vendredi',
                    isToday: true,
                    caption: 'aujourd’hui',
                  ),
                ],
              ),
            ),
            const SizedBox(width: 260, child: LevelBar(value: .2)),
            const RaisedBox(child: Text('Tu as 140 points')),
          ]),
          _Section('BadgeTile, BadgeSeal, StepLadder', [
            for (final (id, name, earned, progress) in [
              ('regular', 'Régulier I', true, null),
              ('virtuoso', 'Virtuose I', false, .6),
              ('podium', 'Podium I', false, null),
            ])
              SizedBox(
                width: 140,
                child: BadgeTile(
                  seal: BadgeSeal(
                    badgeId: id,
                    size: context.metrics.compact ? 54 : 84,
                    progress: progress,
                    locked: !earned && progress == null,
                  ),
                  name: name,
                  status: earned
                      ? 'Obtenu'
                      : progress == null
                      ? '0 sur 1'
                      : '6 sur 10',
                  earned: earned,
                  selected: earned,
                  tag: id == 'virtuoso' ? 'Nouveau' : null,
                  onPressed: _nothing,
                ),
              ),
            const SizedBox(
              width: 260,
              child: StepLadder(
                steps: [
                  LadderStep(
                    title: '10 jours',
                    state: LadderStepState.done,
                    detail: 'Obtenu le 28 octobre',
                  ),
                  LadderStep(
                    title: '50 jours',
                    state: LadderStepState.current,
                    detail: 'Encore 19 jours',
                  ),
                  LadderStep(title: '200 jours', state: LadderStepState.later),
                ],
              ),
            ),
          ]),
          _Section('ActivityCalendar, ReminderPill, FloatingNotice', [
            SizedBox(
              width: 260,
              child: ActivityCalendar(
                semanticLabel: 'Jours joués',
                monthLabels: const ['nov.', null, null, null, 'déc.', null],
                dayLabels: const ['L', 'M', 'M', 'J', 'V', 'S', 'D'],
                weeks: [
                  for (var week = 0; week < 6; week++)
                    [
                      for (var day = 0; day < 7; day++)
                        CalendarDay(
                          sessions: (week * day) % 5,
                          isToday: week == 5 && day == 3,
                          isFuture: week == 5 && day > 3,
                        ),
                    ],
                ],
              ),
            ),
            const ReminderPill(
              icon: Icons.local_fire_department,
              text: 'Joue aujourd’hui pour garder ta série de 4 jours',
              actionLabel: 'Jouer',
              onAction: _nothing,
              onClose: _nothing,
            ),
            const FloatingNotice(
              icon: Icons.local_fire_department,
              title: 'Ta série t’attend',
              text: 'Joue un morceau pour passer à 6 jours.',
              actionLabel: 'Jouer',
              onTap: _nothing,
              onClose: _nothing,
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
