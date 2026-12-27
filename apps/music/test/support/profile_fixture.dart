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

import 'package:music/services/achievements_service.dart';
import 'package:music/services/curator_rewards_service.dart';
import 'package:music/services/profile_service.dart';
import 'package:music/services/streak_service.dart';
import 'package:music/state/play_activity.dart';

/// The player of the drawings: `Refonte-profil-*`, `Refonte-serie-*`,
/// `Refonte-badges-*` and `Refonte-points-*`.

/// The day of the drawings, a Thursday.
final drawnNow = DateTime(2026, 12, 10, 18);

const drawnProfile = PlayerProfile(
  userId: 'me',
  handle: 'camille',
  displayName: 'Camille',
  visibility: 'private',
);

const drawnStreak = StreakView(
  current: 5,
  longest: 9,
  playedToday: true,
  recoverable: false,
  recoverCost: 0,
  recoverableStreak: 0,
);

/// Four days, then yesterday missed.
const drawnStoppedStreak = StreakView(
  current: 0,
  longest: 9,
  playedToday: false,
  recoverable: true,
  recoverCost: 30,
  recoverableStreak: 4,
);

/// [drawnStoppedStreak] with too few points: the server then keeps the cost and
/// withdraws the offer.
final drawnShortStreak = drawnStoppedStreak.copyWith(recoverable: false);

/// The last weeks: how many days ago, and how many pieces that day.
const _played = {
  0: 4, 1: 3, 2: 2, 3: 1, 4: 3, 7: 2, 9: 1, 10: 1, 11: 3, 12: 4, //
  17: 3, 19: 3, 24: 2, 25: 4, 28: 3, 31: 1, 32: 2, 33: 3, 40: 1, 45: 1, //
  52: 2, 54: 1, 61: 1, 72: 1, 74: 2, 80: 1, 95: 1, 101: 2, 117: 1, 130: 1, //
  146: 1,
};

PlayActivity drawnActivity({bool today = true}) => PlayActivity(
  days: [
    for (final MapEntry(key: ago, value: count) in _played.entries)
      if (today || ago > 1)
        DayActivity(
          day: DateTime(2026, 12, 10 - ago),
          count: count,
          avgSyncPct: 84,
        ),
  ],
  totalSessions: 63,
);

AchievementBadgeView _badge(
  String key,
  String family,
  String metric,
  int threshold,
  int value,
  (String, String) label, {
  String description = '',
  String track = '',
  int tier = 0,
  DateTime? earnedAt,
}) => AchievementBadgeView(
  key: key,
  family: family,
  metric: metric,
  threshold: threshold,
  track: track,
  tier: tier,
  earned: value >= threshold,
  value: value > threshold ? threshold : value,
  earnedAt: value >= threshold ? earnedAt ?? DateTime(2026, 10, 28) : null,
  label: {'en': label.$1, 'fr': label.$2},
  description: {'en': description, 'fr': description},
);

List<AchievementBadgeView> _track(
  String track,
  String family,
  String metric,
  int value,
  List<int> thresholds,
  (String, String) label, {
  String Function(int threshold)? description,
  DateTime? earnedAt,
}) => [
  for (final (index, threshold) in thresholds.indexed)
    _badge(
      '${track}_${index + 1}',
      family,
      metric,
      threshold,
      value,
      ('${label.$1} ${'I' * (index + 1)}', '${label.$2} ${'I' * (index + 1)}'),
      description: description?.call(threshold) ?? '',
      track: track,
      tier: index + 1,
      earnedAt: earnedAt,
    ),
];

/// The sixteen badges of the drawings, seven of them earned.
List<AchievementBadgeView> drawnBadges() => [
  _badge('first_performance', 'play', 'session_count', 1, 63, (
    'First performance',
    '1re interprétation',
  )),
  ..._track(
    'performer',
    'play',
    'session_count',
    63,
    [10, 250],
    ('Performer', 'Interprète'),
  ),
  ..._track(
    'repertoire',
    'play',
    'distinct_pieces',
    14,
    [5, 50],
    ('Repertoire', 'Répertoire'),
  ),
  ..._track(
    'virtuoso',
    'play',
    'high_accuracy_sessions',
    6,
    [10, 50],
    ('Virtuoso', 'Virtuose'),
  ),
  ..._track(
    'regular',
    'consistency',
    'days_played',
    31,
    [10, 50, 200],
    ('Regular', 'Régulier'),
    description: (days) =>
        'Joue ou travaille $days jours différents. Ils n’ont pas besoin de se '
        'suivre.',
  ),
  ..._track(
    'streak',
    'consistency',
    'longest_streak',
    9,
    [3, 7, 30],
    ('Streak', 'Série'),
  ),
  _badge('contender', 'ranking', 'ranked_boards', 5, 3, (
    'Contender',
    'Prétendant',
  )),
  ..._track(
    'podium',
    'ranking',
    'top_three_finishes',
    0,
    [1, 5],
    ('Podium', 'Podium'),
  ),
  _badge('season_laureate', 'ranking', 'season_podiums', 1, 0, (
    'Season laureate',
    'Lauréat de saison',
  )),
  ..._track(
    'publisher',
    'contribution',
    'accepted_proposals',
    0,
    [1, 5],
    ('Publisher', 'Éditeur'),
  ),
  _badge('sound_donor', 'contribution', 'accepted_soundfonts', 1, 0, (
    'Sound donor',
    'Donateur de son',
  )),
  _badge('first_note', 'curation', 'rating_count', 1, 3, (
    'First note',
    'Première note',
  )),
  ..._track(
    'curator',
    'curation',
    'rating_count',
    3,
    [10, 50],
    ('Curator', 'Curateur'),
  ),
  ..._track(
    'sharp_ear',
    'curation',
    'aligned_count',
    1,
    [25, 100],
    ('Sharp ear', 'Oreille fine'),
  ),
  _badge('trailblazer', 'curation', 'first_rater_count', 20, 1, (
    'Trailblazer',
    'Éclaireur',
  )),
  ..._track(
    'student',
    'learning',
    'courses_completed',
    1,
    [1, 5],
    ('Student', 'Élève'),
    earnedAt: DateTime(2026, 12, 9),
  ),
];

final drawnMovements = [
  RewardActivityView(
    kind: 'performance',
    amount: 8,
    createdAt: DateTime(2026, 12, 10, 9),
    title: 'Ode à la joie',
    scorePct: 94.3,
  ),
  RewardActivityView(
    kind: 'practice',
    amount: 3,
    createdAt: DateTime(2026, 12, 9, 9),
    title: 'Menuet en sol',
  ),
  RewardActivityView(
    kind: 'coverage',
    amount: 6,
    createdAt: DateTime(2026, 12, 8, 9),
    title: 'Frère Jacques',
  ),
  RewardActivityView(
    kind: 'redeem',
    amount: -30,
    createdAt: DateTime(2026, 12, 3, 9),
    rewardKey: 'streak_freeze',
  ),
];

CuratorRewardsView drawnRewards({
  int lifetime = 220,
  int balance = 140,
  int level = 3,
  int floor = 150,
  int next = 500,
  List<RewardActivityView>? recent,
}) => CuratorRewardsView(
  lifetimePoints: lifetime,
  spendableBalance: balance,
  level: level,
  levelFloor: floor,
  nextLevelAt: next,
  totalRatings: 3,
  coverageContribution: 6,
  alignmentRate: .5,
  badges: const [],
  recent: recent ?? drawnMovements,
);
