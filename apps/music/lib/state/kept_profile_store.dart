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

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/achievements_service.dart';
import '../services/curator_rewards_service.dart';
import '../services/preferences_service.dart';
import '../services/profile_service.dart';
import '../services/streak_service.dart';
import 'global_leaderboard.dart';
import 'instrument_context.dart';
import 'play_activity.dart';

part 'kept_profile_store.g.dart';

/// The player's own profile as they last saw it, for when there is no network
/// (change: keep-music-profile-offline). A part that could not be read then is
/// null.
class KeptProfile {
  const KeptProfile({
    required this.savedAt,
    required this.profile,
    this.activity,
    this.streak,
    this.rewards,
    this.badges,
    this.standing,
    this.instrument,
  });

  final DateTime savedAt;
  final PlayerProfile profile;
  final PlayActivity? activity;
  final StreakView? streak;

  /// The level and the points, without the badges nor the movements.
  final CuratorRewardsView? rewards;

  /// As the server gives them, to be grouped again in the language in use.
  final List<AchievementBadgeView>? badges;

  /// The place in the season for [instrument], without the other players.
  final GlobalLeaderboard? standing;
  final AppInstrument? instrument;

  String encode() => jsonEncode({
    'at': savedAt.millisecondsSinceEpoch,
    'profile': {
      'id': profile.userId,
      'handle': profile.handle,
      'name': profile.displayName,
      'visibility': profile.visibility,
    },
    if (activity case final a?)
      'activity': {
        'sessions': a.totalSessions,
        'practices': a.totalPractices,
        'days': [
          for (final d in a.days)
            [d.day.toIso8601String(), d.count, d.avgSyncPct, d.practiceCount],
        ],
      },
    if (streak case final s?) 'streak': [s.current, s.longest],
    if (rewards case final r?)
      'rewards': [
        r.lifetimePoints,
        r.spendableBalance,
        r.level,
        r.levelFloor,
        r.nextLevelAt,
      ],
    if (badges case final badges?)
      'badges': [
        for (final b in badges)
          {
            'key': b.key,
            'family': b.family,
            'metric': b.metric,
            'threshold': b.threshold,
            'track': b.track,
            'tier': b.tier,
            'earned': b.earned,
            'value': b.value,
            'at': b.earnedAt?.millisecondsSinceEpoch,
            'label': b.label,
            'description': b.description,
          },
      ],
    if (standing case final s?)
      'standing': {
        'instrument': instrument?.name,
        'rank': s.own?.rank,
        'total': s.total,
      },
  });

  /// Throws on anything [encode] did not write.
  static KeptProfile decode(String raw) {
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final profile = json['profile'] as Map<String, dynamic>;
    final standing = json['standing'] as Map<String, dynamic>?;
    final userId = profile['id'] as String;
    return KeptProfile(
      savedAt: _date(json['at'] as int),
      profile: PlayerProfile(
        userId: userId,
        handle: profile['handle'] as String?,
        displayName: profile['name'] as String?,
        visibility: profile['visibility'] as String,
      ),
      activity: _activity(json['activity'] as Map<String, dynamic>?),
      streak: switch (json['streak']) {
        // Whether it can be saved is for the server to say, now.
        [final int current, final int longest] => StreakView.none.copyWith(
          current: current,
          longest: longest,
        ),
        _ => null,
      },
      rewards: switch (json['rewards']) {
        [
          final int lifetime,
          final int balance,
          final int level,
          final int floor,
          final int next,
        ] =>
          CuratorRewardsView(
            lifetimePoints: lifetime,
            spendableBalance: balance,
            level: level,
            levelFloor: floor,
            nextLevelAt: next,
            totalRatings: 0,
            coverageContribution: 0,
            alignmentRate: 0,
            badges: const [],
            recent: const [],
          ),
        _ => null,
      },
      badges: (json['badges'] as List?)
          ?.cast<Map<String, dynamic>>()
          .map(_badge)
          .toList(),
      standing: standing == null ? null : _standing(standing, userId),
      instrument: AppInstrument.values.asNameMap()[standing?['instrument']],
    );
  }

  static DateTime _date(int ms) => DateTime.fromMillisecondsSinceEpoch(ms);

  static PlayActivity? _activity(Map<String, dynamic>? json) => json == null
      ? null
      : PlayActivity(
          totalSessions: json['sessions'] as int,
          totalPractices: json['practices'] as int,
          days: [
            for (final day in (json['days'] as List).cast<List<dynamic>>())
              DayActivity(
                day: DateTime.parse(day[0] as String),
                count: day[1] as int,
                avgSyncPct: (day[2] as num).toDouble(),
                practiceCount: day[3] as int,
              ),
          ],
        );

  static AchievementBadgeView _badge(Map<String, dynamic> json) =>
      AchievementBadgeView(
        key: json['key'] as String,
        family: json['family'] as String,
        metric: json['metric'] as String,
        threshold: json['threshold'] as int,
        track: json['track'] as String,
        tier: json['tier'] as int,
        earned: json['earned'] as bool,
        value: json['value'] as int,
        earnedAt: switch (json['at']) {
          final int at => _date(at),
          _ => null,
        },
        label: (json['label'] as Map).cast<String, String>(),
        description: (json['description'] as Map).cast<String, String>(),
      );

  static GlobalLeaderboard _standing(
    Map<String, dynamic> json,
    String userId,
  ) => GlobalLeaderboard(
    seasonId: '',
    entries: const [],
    total: json['total'] as int,
    own: switch (json['rank']) {
      final int rank => GlobalLeaderboardEntry(
        rank: rank,
        userId: userId,
        handle: null,
        displayName: null,
        score: 0,
        contributingPieces: 0,
        reachedAtMs: 0,
      ),
      _ => null,
    },
  );
}

/// Where it is kept, by account. Neither reading nor writing ever throws.
class KeptProfileStore {
  const KeptProfileStore(this._prefs);

  final PreferencesService _prefs;

  static String keyOf(String userId) => 'profile_kept:$userId';

  Future<KeptProfile?> read(String userId) async {
    try {
      final raw = await _prefs.getString(keyOf(userId));
      return raw == null ? null : KeptProfile.decode(raw);
    } catch (e) {
      debugPrint('kept profile not read: $e');
      return null;
    }
  }

  Future<void> write(KeptProfile kept) async {
    try {
      await _prefs.setString(keyOf(kept.profile.userId), kept.encode());
    } catch (e) {
      debugPrint('profile not kept: $e');
    }
  }
}

@Riverpod(keepAlive: true)
KeptProfileStore keptProfileStore(Ref ref) =>
    KeptProfileStore(ref.watch(preferencesServiceProvider));
