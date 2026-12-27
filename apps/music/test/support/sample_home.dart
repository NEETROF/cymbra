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

/// Not on the device in the offline drawings.
const _absent = {'Menuet en sol', 'Pop à la noire'};

/// The home of the drawings. [onAction] receives the name of what was tapped.
HomeView sampleHome({
  required bool drums,
  void Function(String name)? onAction,
  bool community = true,
  bool offline = false,
}) {
  void Function() act(String name) =>
      () => onAction?.call(name);
  HomePiece piece(String title, int score, [String composer = '']) => HomePiece(
    title: title,
    composer: composer,
    score: score,
    onPlay: offline && _absent.contains(title) ? null : act(title),
  );
  return HomeView(
    latest: drums
        ? piece('Groove ouvert', 48, 'Cymbra')
        : piece('Arabesque n° 1', 45, 'Claude Debussy'),
    others: drums
        ? [piece('Disco', 55), piece('Autour des fûts', 15)]
        : [piece('Gymnopédie n° 1', 52), piece('Frère Jacques', 20)],
    replay: drums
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
        ? HomeKit(onSetUp: act('kit'))
        : HomeLesson(
            title: 'La noire et la blanche',
            done: 1,
            total: 6,
            onContinue: act('lesson'),
          ),
    playedDays: const {1, 2, 3, 4},
    streak: 5,
    onStreak: act('streak'),
    onProfile: act('profile'),
    onAll: act('all'),
    onDiscord: community ? act('discord') : null,
    offline: offline,
  );
}

/// The first day of the drawings, with an account or as a guest.
FirstDayView sampleFirstDay({
  required bool drums,
  void Function(String name)? onAction,
  bool guest = false,
  bool offline = false,
}) {
  void Function() act(String name) =>
      () => onAction?.call(name);
  HomeSuggestion piece(String title, String level) =>
      HomeSuggestion(title: title, level: level, onPlay: act(title));
  return FirstDayView(
    suggestions: drums
        ? [
            piece('Premiers pas', 'Débutant'),
            piece('Rock basique', 'Débutant'),
            piece('Groove ouvert', 'Intermédiaire'),
          ]
        : [
            piece('Ode à la joie', 'Débutant'),
            piece('Ah ! vous dirai-je', 'Débutant'),
            piece('Menuet en sol', 'Intermédiaire'),
          ],
    side: drums
        ? HomeKit(onSetUp: act('kit'), pieces: 4)
        : HomeLesson(
            title: 'Trouver le Do',
            done: 0,
            total: 6,
            onContinue: act('lesson'),
          ),
    playedDays: const {},
    streak: 0,
    onChoose: act('choose'),
    onStreak: act('streak'),
    onProfile: act('profile'),
    onSignIn: guest ? act('sign in') : null,
    onSettings: guest ? act('settings') : null,
    onDiscord: act('discord'),
    offline: offline,
  );
}
