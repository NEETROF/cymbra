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

/// The home of the drawings. [onAction] receives the name of what was tapped.
HomeView sampleHome({
  required bool drums,
  void Function(String name)? onAction,
  bool community = true,
}) {
  void Function() act(String name) =>
      () => onAction?.call(name);
  HomePiece piece(String title, int score, [String composer = '']) => HomePiece(
    title: title,
    composer: composer,
    score: score,
    onPlay: act(title),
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
  );
}
