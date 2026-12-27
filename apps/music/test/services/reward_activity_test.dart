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

import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/services/curator_rewards_service.dart';
import 'package:music/src/grpc/score.pb.dart' as score;

void main() {
  test('the first level is 1, one above the number the server sends', () {
    final fresh = curatorRewardsFromProto(
      score.CuratorRewards(nextLevelAt: Int64(50)),
    );
    expect(fresh.level, 1);
    expect(fresh.levelProgress, 0);

    final later = curatorRewardsFromProto(
      score.CuratorRewards(
        level: Int64(3),
        lifetimePoints: Int64(500),
        levelFloor: Int64(400),
        nextLevelAt: Int64(600),
      ),
    );
    expect(later.level, 4);
    // The way to the next level still follows the server's points.
    expect(later.levelProgress, 0.5);
  });

  test('a movement keeps the title, its languages and the score', () {
    final view = rewardActivityFromProto(
      score.RewardActivity(
        kind: 'performance',
        amount: 8,
        title: 'An die Freude',
        scorePct: 94,
        localizedNames: [
          score.CatalogLocalizedName(lang: 'fr', title: 'Ode à la joie'),
          score.CatalogLocalizedName(lang: 'es'),
        ],
      ),
    );
    expect(view.amount, 8);
    expect(view.title, 'An die Freude');
    expect(view.scorePct, 94);
    expect(view.localizedNames['fr']?.title, 'Ode à la joie');
    expect(view.localizedNames['es']?.title, isNull);
  });

  test('a server that sends no title leaves it out', () {
    final view = rewardActivityFromProto(
      score.RewardActivity(kind: 'practice', amount: 3),
    );
    expect(view.title, isNull);
    expect(view.scorePct, isNull);
    expect(view.localizedNames, isEmpty);
  });
}
