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

/// Stands in for the app's file: no leaderboards, so no standing on a card.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'leaderboard.dart';

final myStandingsProvider =
    NotifierProvider<MyStandings, Map<String, LeaderboardStanding>>(
      MyStandings.new,
    );

class MyStandings extends Notifier<Map<String, LeaderboardStanding>> {
  @override
  Map<String, LeaderboardStanding> build() => const {};

  void request(String scoreId) {}
}
