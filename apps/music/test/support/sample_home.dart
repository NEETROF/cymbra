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
import 'package:music/components/floating_notices.dart';
import 'package:music/screens/home_view.dart';
import 'package:music/state/practice_places.dart' show PracticeSteps;

import 'long_titles.dart';

/// Not on the device in the offline drawings.
const _absent = {'Menuet en sol', 'Pop à la noire'};

/// The first notes of the drawn pieces. The Arabesque has none: the server
/// cannot tell its opening on one staff.
const drawnOpenings = {
  'Gymnopédie n° 1':
      '1 G2 2 3/4 r/4 F5/4 A5/4 | G5/4 F5/4 C5/4 | B4/4 C5/4 D5/4',
  'Frère Jacques': '1 G2 0 4/4 C4/4 D4/4 E4/4 C4/4 | C4/4 D4/4 E4/4 C4/4',
  'Menuet en sol':
      '1 G2 1 3/4 D5/4 G4/8 A4/8 B4/8 C5/8 | D5/4 G4/4 G4/4 | '
      'E5/4 C5/8 D5/8 E5/8 F5/8',
  'Ode à la joie':
      '1 G2 0 4/4 E4/4 E4/4 F4/4 G4/4 | G4/4 F4/4 E4/4 D4/4 | '
      'C4/4 C4/4 D4/4 E4/4',
  'Ah ! vous dirai-je': '1 G2 0 2/4 C5/4 C5/4 | G5/4 G5/4 | A5/4 A5/4',
  'Groove ouvert':
      '1 P 0 4/4 G5x+A5x/4 C5+G5x/8 G5x/8 G5x/8 G5x/8 C5+G5x/8 G5o/8 & '
      'F4/8 r/8 r/4 F4/8 F4/8 r/4',
  'Disco':
      '1 P 0 4/4 G5x/8 G5o/8 C5+G5x/8 G5o/8 G5x/8 G5o/8 C5+G5x/8 G5o/8 & '
      'F4/4 F4/4 F4/4 F4/4',
  'Rock basique':
      '1 P 0 4/4 G5x/8 G5x/8 C5+G5x/8 G5x/8 G5x/8 G5x/8 C5+G5x/8 G5x/8 & '
      'F4/4 r/4 F4/4 r/4',
  'Premiers pas': '1 P 0 4/4 G5x/4 C5+G5x/4 G5x/4 C5+G5x/4 & F4/4 r/4 F4/4 r/4',
};

const PracticeSteps _steps = (free: 60, mastered: 90);

/// The home of the drawings, with [places] pieces in progress out of three.
/// [onAction] receives the name of what was tapped, "swap" before that of a piece
/// to set aside. [partial] when the latest piece reached 85 % in part only.
/// Not in the drawings: none [scored], and another title for the [latest].
/// [long] gives the pieces their long titles.
/// [onDevice] is false when every piece played needs the network, and
/// [pathDone] true once every lesson is done.
HomeView sampleHome({
  required bool drums,
  void Function(String name)? onAction,
  int places = 3,
  bool partial = false,
  bool offline = false,
  bool connected = true,
  bool onDevice = true,
  bool scored = true,
  bool pathDone = false,
  bool sessionDone = false,
  String? latest,
  bool long = false,
  Widget? reminder,
}) {
  String named(String title) => long ? longTitles[title] ?? title : title;
  void Function() act(String name) =>
      () => onAction?.call(name);
  HomeNotes notes(String title) => HomeNotes(
    opening: drawnOpenings[title],
    drums: drums,
    timeSignature: '4/4',
  );
  HomeSuggestion toTry(String title, [String level = 'Débutant']) =>
      HomeSuggestion(
        notes: notes(title),
        title: named(title),
        level: level,
        onPlay: act(title),
      );
  final HomePart? part = !partial
      ? null
      : drums
      ? const HomePart(
          name: 'Sans la grosse caisse',
          score: 85,
          mark: HomePartMark.kit,
        )
      : const HomePart(
          name: 'Main droite',
          score: 85,
          mark: HomePartMark.rightHand,
        );
  HomePiece piece(
    String title,
    int score, {
    String composer = '',
    HomePart? part,
    bool freed = false,
  }) => HomePiece(
    title: named(title),
    notes: notes(title),
    composer: composer,
    score: scored ? score : null,
    part: part,
    standing: score < 60
        ? null
        : score >= 90
        ? HomeStanding.mastered
        : freed
        ? HomeStanding.justFreed
        : HomeStanding.toPolish,
    onSwap: score < 60 ? act('swap $title') : null,
    onPlay: !onDevice || offline && _absent.contains(title) ? null : act(title),
  );
  final inProgress = drums
      ? [
          piece(latest ?? 'Groove ouvert', 48, composer: 'Cymbra', part: part),
          if (places == 3) piece('Disco', 55),
          piece('Autour des fûts', 15),
        ]
      : [
          piece(
            latest ?? 'Arabesque n° 1',
            45,
            composer: 'Claude Debussy',
            part: part,
          ),
          if (places == 3) piece('Gymnopédie n° 1', 52),
          piece('Frère Jacques', 20),
        ];
  final freed = drums
      ? piece('Disco', 63, freed: true)
      : piece('Gymnopédie n° 1', 64, freed: true);
  final included = drums
      ? [toTry('Premiers pas'), toTry('Rock basique'), toTry('Pop à la noire')]
      : [
          toTry('Ode à la joie'),
          toTry('Ah ! vous dirai-je'),
          toTry('Menuet en sol', 'Intermédiaire'),
        ];
  return HomeView(
    steps: _steps,
    places: inProgress.take(places).toList(),
    onChoose: act('choose'),
    onScores: act('scores'),
    noneHere: !onDevice,
    replay: !onDevice
        ? included
        : switch (places) {
            0 => [freed, ...included.take(2)],
            1 => [
              if (drums) toTry('Disco', 'Intermédiaire') else included.last,
              ...included.take(2),
            ],
            _ when drums => [
              if (places == 2) freed,
              piece('Rock basique', 82),
              piece('Premiers pas', 96),
              if (places == 3) piece('Pop à la noire', 92),
            ],
            _ => [
              if (places == 2) freed,
              piece('Menuet en sol', 78),
              piece('Ode à la joie', 94),
              if (places == 3) piece('Ah ! vous dirai-je', 91),
            ],
          },
    side: drums
        ? HomeKit(connected: connected, onOpen: act('kit'))
        : pathDone
        ? HomeLesson(
            title: 'Toutes les leçons sont faites',
            finished: true,
            done: 6,
            total: 6,
            onContinue: act('lesson'),
          )
        : HomeSession(
            title: sessionDone ? null : 'La noire et la blanche',
            done: sessionDone ? 2 : 0,
            goal: 2,
            onContinue: act('lesson'),
          ),
    playedDays: const {1, 2, 3, 4},
    player: HomeMember(
      streak: 5,
      onStreak: act('streak'),
      onProfile: act('profile'),
      onSettings: act('settings'),
    ),
    offline: offline,
    reminder: reminder,
  );
}

/// `Refonte-serie-rappel-*`.
Widget sampleReminder([void Function(String name)? onAction]) => ReminderPill(
  icon: Icons.local_fire_department,
  text: 'Joue aujourd’hui pour garder ta série de 4 jours',
  actionLabel: 'Jouer',
  onAction: () => onAction?.call('reminder'),
  onClose: () => onAction?.call('close reminder'),
);

/// The home of the drawings before any piece. Not in the drawings: a piano
/// without a [lesson].
HomeView sampleFirstDay({
  required bool drums,
  void Function(String name)? onAction,
  bool guest = false,
  bool offline = false,
  bool connected = true,
  bool lesson = true,
}) {
  void Function() act(String name) =>
      () => onAction?.call(name);
  HomeSuggestion toTry(String title, [String level = 'Débutant']) =>
      HomeSuggestion(
        notes: HomeNotes(
          opening: drawnOpenings[title],
          drums: drums,
          timeSignature: '4/4',
        ),
        title: title,
        level: level,
        onPlay: act(title),
      );
  return HomeView(
    firstDay: true,
    steps: _steps,
    places: const [],
    onChoose: act('choose'),
    onScores: act('scores'),
    replay: drums
        ? [
            toTry('Premiers pas'),
            toTry('Rock basique'),
            toTry('Groove ouvert', 'Intermédiaire'),
          ]
        : [
            toTry('Ode à la joie'),
            toTry('Ah ! vous dirai-je'),
            toTry('Menuet en sol', 'Intermédiaire'),
          ],
    side: drums
        ? HomeKit(connected: connected, onOpen: act('kit'))
        : !lesson
        ? null
        : HomeLesson(
            title: 'Trouver le Do',
            done: 0,
            total: 6,
            onContinue: act('lesson'),
          ),
    playedDays: const {},
    player: guest
        ? HomeGuest(onSignIn: act('sign in'), onSettings: act('settings'))
        : HomeMember(
            streak: 0,
            onStreak: act('streak'),
            onProfile: act('profile'),
            onSettings: act('settings'),
          ),
    offline: offline,
  );
}

/// The home while the pieces arrive.
HomeWaitingView sampleWaitingHome() => HomeWaitingView(
  player: HomeMember(
    streak: null,
    onStreak: () {},
    onProfile: () {},
    onSettings: () {},
  ),
);
