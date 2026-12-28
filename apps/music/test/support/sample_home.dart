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

import 'package:music/screens/home_view.dart';
import 'package:music/state/home_pieces.dart' show PathStep;

/// Not on the device in the offline drawings.
const _absent = {'Menuet en sol', 'Pop à la noire'};

/// The first notes of the drawn pieces. The Arabesque has none: the server
/// cannot tell its opening on one staff.
const _openings = {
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

/// The home of the drawings. [onAction] receives the name of what was tapped.
/// Not in the drawings: none [scored], and another title for the [latest].
/// [onDevice] is false when every piece played needs the network, and
/// [pathDone] true once every lesson is done.
HomeView sampleHome({
  required bool drums,
  void Function(String name)? onAction,
  bool offline = false,
  bool connected = true,
  bool onDevice = true,
  bool scored = true,
  bool pathDone = false,
  String? latest,
}) {
  void Function() act(String name) =>
      () => onAction?.call(name);
  HomeNotes notes(String title) =>
      HomeNotes(opening: _openings[title], drums: drums, timeSignature: '4/4');
  HomeSuggestion toTry(String title, [String level = 'Débutant']) =>
      HomeSuggestion(
        notes: notes(title),
        title: title,
        level: level,
        onPlay: act(title),
      );
  HomePiece piece(String title, int score, [String composer = '']) => HomePiece(
    title: title,
    notes: notes(title),
    composer: composer,
    score: scored ? score : null,
    onPlay: !onDevice || offline && _absent.contains(title) ? null : act(title),
  );
  return HomeView(
    latest: drums
        ? piece(latest ?? 'Groove ouvert', 48, 'Cymbra')
        : piece(latest ?? 'Arabesque n° 1', 45, 'Claude Debussy'),
    others: drums
        ? [piece('Disco', 55), piece('Autour des fûts', 15)]
        : [piece('Gymnopédie n° 1', 52), piece('Frère Jacques', 20)],
    noneHere: !onDevice,
    replay: !onDevice
        ? drums
              ? [
                  toTry('Premiers pas'),
                  toTry('Rock basique'),
                  toTry('Pop à la noire'),
                ]
              : [
                  toTry('Ode à la joie'),
                  toTry('Ah ! vous dirai-je'),
                  toTry('Menuet en sol', 'Intermédiaire'),
                ]
        : drums
        ? [
            piece('Rock basique', 82),
            piece('Premiers pas', 96),
            piece('Pop à la noire', 92),
          ]
        : [
            piece('Menuet en sol', 78),
            piece('Ode à la joie', 94),
            piece('Ah ! vous dirai-je', 91),
          ],
    side: drums
        ? HomeKit(connected: connected, onOpen: act('kit'))
        : HomeLesson(
            title: pathDone
                ? 'Toutes les leçons sont faites'
                : 'La noire et la blanche',
            step: pathDone ? PathStep.finished : PathStep.next,
            done: pathDone ? 6 : 1,
            total: 6,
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
  );
}

/// The first pieces of the drawings: [played] is 0, 1 or 3. Not in the drawings:
/// a piano without a [lesson].
FirstPiecesView sampleFirstPieces({
  required bool drums,
  void Function(String name)? onAction,
  int played = 0,
  bool guest = false,
  bool offline = false,
  bool connected = true,
  bool lesson = true,
}) {
  void Function() act(String name) =>
      () => onAction?.call(name);
  HomeNotes notes(String title) =>
      HomeNotes(opening: _openings[title], drums: drums, timeSignature: '4/4');
  HomeSuggestion toTry(String title, [String level = 'Débutant']) =>
      HomeSuggestion(
        notes: notes(title),
        title: title,
        level: level,
        onPlay: act(title),
      );
  HomePiece done(String title, int? score, [String composer = '']) => HomePiece(
    title: title,
    notes: notes(title),
    composer: composer,
    score: score,
    onPlay: act(title),
  );
  final score = played > 1 ? (drums ? 48 : 45) : null;
  return FirstPiecesView(
    latest: switch ((played, drums)) {
      (0, _) => null,
      (_, true) => done('Groove ouvert', score, 'Cymbra'),
      (_, false) => done('Arabesque n° 1', score, 'Claude Debussy'),
    },
    pieces: switch ((played, drums)) {
      (3, true) => [
        done('Disco', 55),
        done('Autour des fûts', null),
        toTry('Premiers pas'),
      ],
      (3, false) => [
        done('Gymnopédie n° 1', 52),
        done('Frère Jacques', null),
        toTry('Ode à la joie'),
      ],
      (_, true) => [
        toTry('Premiers pas'),
        toTry('Rock basique'),
        toTry(played == 0 ? 'Groove ouvert' : 'Disco', 'Intermédiaire'),
      ],
      (_, false) => [
        toTry('Ode à la joie'),
        toTry('Ah ! vous dirai-je'),
        toTry('Menuet en sol', 'Intermédiaire'),
      ],
    },
    side: drums
        ? HomeKit(connected: connected, onOpen: act('kit'), pieces: 4)
        : !lesson
        ? null
        : HomeLesson(
            title: 'Trouver le Do',
            step: PathStep.first,
            done: 0,
            total: 6,
            onContinue: act('lesson'),
          ),
    playedDays: played == 0 ? const {} : const {1},
    player: guest
        ? HomeGuest(onSignIn: act('sign in'), onSettings: act('settings'))
        : HomeMember(
            streak: played == 0 ? 0 : 1,
            onStreak: act('streak'),
            onProfile: act('profile'),
            onSettings: act('settings'),
          ),
    onChoose: act('choose'),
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
