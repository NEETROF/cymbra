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

/// The rankings of the season, to be compared with
/// `design/music/project/Refonte-classements-*`. The rail of the
/// menu is not there. Tagged `golden` so the cross-platform gate skips it;
/// refresh with:
///   flutter test --tags golden test/screenshots/community_screens_test.dart \
///     --update-goldens
@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/screens/community_screen.dart';
import 'package:music/services/connectivity_service.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/services/profile_service.dart';
import 'package:music/state/global_leaderboard.dart';
import 'package:music/state/instrument_context.dart';
import 'package:music/state/leaderboard.dart';
import 'package:music/state/play_activity.dart';
import 'package:music/state/play_activity_notifier.dart';
import 'package:music/state/profile_notifier.dart';

import '../support/community_samples.dart';
import '../support/global_leaderboard_fakes.dart';
import '../support/hub_harness.dart';
import '../support/prefs_fakes.dart';
import '../support/screen_shots.dart';

GlobalLeaderboard _board(List<(String, double, int)> players, int total) {
  final own = players.indexWhere((p) => p.$1 == 'Camille');
  return GlobalLeaderboard(
    seasonId: '',
    total: total,
    own: globalEntry(rank: own + 1, userId: 'me', score: players[own].$2),
    entries: [
      for (final (index, (name, score, pieces)) in players.indexed)
        globalEntry(
          rank: index + 1,
          userId: index == own ? 'me' : 'player-$index',
          handle: name,
          score: score,
          contributingPieces: pieces,
        ),
    ],
  );
}

/// The season of November, as drawn.
final _past = sampleBoard(
  const [
    ('Noam', 27.2, 23),
    ('Inès', 26.4, 22),
    ('Tom', 25.1, 20),
    ('Hugo', 24.6, 17),
    (null, 23.8, 19),
    ('Sacha', 23.4, 18),
    ('Pianissimo', 22.6, 21),
    ('Clara', 21.9, 17),
    ('Mirabelle', 21.5, 16),
    ('Jeanne', 20.8, 19),
  ],
  own: (28, 12.6),
  total: 240,
  seasonId: '2026-11-02',
);

Future<void> _openSeasons(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('community-season')));
  await tester.pumpAndSettle();
}

/// The player whose profile is opened, `player-1`: 186 pieces since the summer.
final _mirabelle = [
  playerProfileProvider('player-1').overrideWith(
    (ref) async => const PlayerProfile(
      userId: 'player-1',
      handle: 'mirabelle',
      displayName: 'Mirabelle',
      visibility: 'public',
    ),
  ),
  playActivityProvider('player-1').overrideWith(
    (ref) async => PlayActivity(
      days: [
        for (var i = 0; i < 120; i += i % 5 == 0 ? 2 : 1)
          DayActivity(
            day: DateTime(2026, 12, 23).subtract(Duration(days: i)),
            count: 1 + i % 4,
            avgSyncPct: 84,
          ),
      ],
      totalSessions: 186,
    ),
  ),
];

typedef _Scene = ({
  FakeGlobalLeaderboardService Function() service,
  bool signedIn,
  AppInstrument instrument,
  Future<void> Function(WidgetTester)? go,
});

_Scene _scene(
  FakeGlobalLeaderboardService Function() service, {
  bool signedIn = true,
  AppInstrument instrument = AppInstrument.keyboard,
  Future<void> Function(WidgetTester)? go,
}) => (service: service, signedIn: signedIn, instrument: instrument, go: go);

final _scenes = <String, _Scene>{
  'classements-seul': _scene(
    () => serviceWith(_board(const [('Camille', 3.2, 2)], 1)),
  ),
  'classements-toi': _scene(
    () => serviceWith(
      _board(const [
        ('Mirabelle', 24.6, 18),
        ('Noam', 23.9, 21),
        ('Inès', 22.4, 17),
        ('Tom', 21.8, 19),
        ('Pianissimo', 21.1, 16),
        ('Camille', 20.9, 15),
        ('Jeanne', 20.7, 15),
        ('Karim', 19.9, 18),
        ('Lou', 19.2, 14),
      ], 212),
    ),
  ),
  'classements-saison': _scene(() => serviceWith(drawnSeason)),
  'classements-saisons': _scene(
    () => serviceWith(drawnSeason),
    go: _openSeasons,
  ),
  'classements-passee': _scene(
    () => FakeGlobalLeaderboardService(
      seasons: drawnSeasons,
      boards: {
        FakeGlobalLeaderboardService.key(LeaderboardMode.tempo, ''):
            drawnSeason,
        FakeGlobalLeaderboardService.key(LeaderboardMode.tempo, '2026-11-02'):
            _past,
      },
    ),
    go: (tester) async {
      await _openSeasons(tester);
      await tester.tap(find.textContaining('2 nov').last);
      await tester.pumpAndSettle();
    },
  ),
  'classements-joueur': _scene(
    () => serviceWith(drawnSeason),
    go: (tester) async {
      await tester.tap(find.text('Mirabelle').first);
      await tester.pumpAndSettle();
    },
  ),
  'classements-vide': _scene(() => serviceWith(null)),
  'classements-invite': _scene(() => serviceWith(null), signedIn: false),
  'batterie-classements-vide': _scene(
    () => serviceWith(null),
    instrument: AppInstrument.drums,
  ),
};

void main() {
  WidgetsApp.debugAllowBannerOverride = false;
  for (final MapEntry(key: name, value: scene) in _scenes.entries) {
    for (final shot in contentShots()) {
      final file = 'Refonte-$name-${shot.suffix}';
      testWidgets(file, (tester) async {
        await shot.on(() async {
          setContent(tester, shot);
          await tester.pumpWidget(
            inContainer(
              communityContainer(
                scene.service(),
                signedIn: scene.signedIn,
                instrument: scene.instrument,
                brightness: shot.light ? Brightness.light : Brightness.dark,
                overrides: [
                  ..._mirabelle,
                  connectivityServiceProvider.overrideWithValue(
                    const FixedNetwork(offline: false),
                  ),
                  preferencesServiceProvider.overrideWithValue(
                    FakePreferencesService(),
                  ),
                ],
              ),
              const CommunityScreen(),
              locale: const Locale('fr'),
            ),
          );
          await tester.pumpAndSettle();
          await scene.go?.call(tester);
          await expectShot(file);
        });
      });
    }
  }
}
