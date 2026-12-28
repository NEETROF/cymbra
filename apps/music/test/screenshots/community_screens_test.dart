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

/// The player's own row in the ranking of the season, to be compared with
/// `design/music/project/Refonte-classements-{seul,toi}-*`. The rail of the
/// menu is not there. Tagged `golden` so the cross-platform gate skips it;
/// refresh with:
///   flutter test --tags golden test/screenshots/community_screens_test.dart \
///     --update-goldens
@Tags(['golden'])
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/screens/community_screen.dart';
import 'package:music/services/connectivity_service.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/state/global_leaderboard.dart';

import '../support/community_samples.dart';
import '../support/global_leaderboard_fakes.dart';
import '../support/hub_harness.dart';
import '../support/prefs_fakes.dart';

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

void main() {
  WidgetsApp.debugAllowBannerOverride = false;
  final boards = {
    'seul': _board(const [('Camille', 3.2, 2)], 1),
    'toi': _board(const [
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
  };
  for (final MapEntry(key: name, value: board) in boards.entries) {
    for (final (suffix, format, brightness) in const [
      ('clair-mobile', DrawnFormat.phone, Brightness.light),
      ('tablette', DrawnFormat.tablet, Brightness.dark),
    ]) {
      final file = 'Refonte-classements-$name-$suffix';
      testWidgets(file, (tester) async {
        debugDefaultTargetPlatformOverride = format.platform;
        format.applyTo(tester);
        await tester.pumpWidget(
          inContainer(
            communityContainer(
              serviceWith(board),
              brightness: brightness,
              overrides: [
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
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('shots/$file.png'),
        );
        debugDefaultTargetPlatformOverride = null;
      });
    }
  }
}
