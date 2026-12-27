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

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/state/best_score.dart';
import 'package:music/state/leaderboard.dart';
import 'package:music/state/leaderboard_notifier.dart';
import 'package:music/state/session_notifier.dart';

LeaderboardEntry _own(double subscore) => LeaderboardEntry(
  rank: 1,
  userId: 'me',
  handle: '@me',
  displayName: null,
  subscore: subscore,
  tiebreakMetric: 10,
  achievedAtMs: 1,
);

void main() {
  Future<double?> best({
    bool online = true,
    double? tempo,
    double? reaction,
  }) async {
    final container = ProviderContainer(
      overrides: [
        canUseOnlineServicesProvider.overrideWithValue(online),
        for (final (mode, own) in [
          (LeaderboardMode.tempo, tempo),
          (LeaderboardMode.reaction, reaction),
        ])
          leaderboardProvider('piece', mode).overrideWith(
            (_) async => Leaderboard(
              entries: const [],
              own: own == null ? null : _own(own),
              total: 0,
            ),
          ),
      ],
    );
    addTearDown(container.dispose);
    container.listen(bestScoreProvider('piece'), (_, _) {});
    return container.read(bestScoreProvider('piece').future);
  }

  test('the best of the two ways to play', () async {
    expect(await best(tempo: 62, reaction: 81), 81);
    expect(await best(tempo: 62), 62);
  });

  test('none before the first scored run', () async {
    expect(await best(), isNull);
  });

  test('none without an account', () async {
    expect(await best(online: false, tempo: 62), isNull);
  });
}
