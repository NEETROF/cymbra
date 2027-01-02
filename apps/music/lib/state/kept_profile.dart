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

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/achievements_service.dart';
import '../services/connectivity_service.dart';
import 'achievements_notifier.dart';
import 'curator_profile_notifier.dart';
import 'global_leaderboard_notifier.dart';
import 'global_leaderboard.dart';
import 'instrument_context.dart';
import 'kept_profile_store.dart';
import 'leaderboard.dart';
import 'now_provider.dart';
import 'play_activity_notifier.dart';
import 'profile_asked_again.dart';
import 'profile_notifier.dart';
import 'session_notifier.dart';
import 'streak_notifier.dart';
import 'sync_retry.dart';

part 'kept_profile.g.dart';

/// Keeps the player's own profile on the device each time it was read whole
/// (change: keep-music-profile-offline). Alive while the profile is shown.
@riverpod
void profileKeeper(Ref ref) {
  final userId = ref.watch(currentUserIdProvider);
  // Without network what is shown may be from before, or empty.
  if (userId == null || ref.watch(isOnlineNowProvider).valueOrNull != true) {
    return;
  }
  final instrument = ref.watch(effectiveInstrumentContextProvider);
  final profile = ref.watch(playerProfileProvider(userId));
  final activity = ref.watch(playActivityProvider(userId));
  final streak = ref.watch(streakProvider);
  final rewards = ref.watch(curatorProfileProvider);
  final badges = ref.watch(achievementsProvider);
  final standing = ref.watch(
    globalLeaderboardProvider(LeaderboardMode.tempo, '', instrument),
  );
  final parts = [profile, activity, streak, rewards, badges, standing];
  if (profile is! AsyncData || parts.any((part) => part.isLoading)) return;
  T? read<T>(AsyncValue<T> part) => part.hasError ? null : part.valueOrNull;
  unawaited(
    ref
        .read(keptProfileStoreProvider)
        .write(
          KeptProfile(
            savedAt: ref.read(nowFnProvider)(),
            profile: profile.requireValue,
            activity: read(activity),
            streak: ref.watch(canUseOnlineServicesProvider)
                ? read(streak)
                : null,
            rewards: read(rewards),
            badges: switch (read(badges)) {
              null => null,
              final view => _allBadges(view),
            },
            standing: read(standing),
            instrument: instrument,
          ),
        ),
  );
}

List<AchievementBadgeView> _allBadges(AchievementsView view) => [
  for (final family in view.families)
    for (final tile in family.tiles) ...tile.ladder,
];

@riverpod
Future<KeptProfile?> keptProfile(Ref ref, String userId) =>
    ref.watch(keptProfileStoreProvider).read(userId);

/// The kept profile while it stands in for the player's own, null when theirs is
/// shown. It does when there is no network and nothing was read, and until the
/// answer once the network is back.
@riverpod
class ShownKeptProfile extends _$ShownKeptProfile {
  /// The network is announced a little before it answers.
  static const _delays = [
    Duration(seconds: 1),
    Duration(seconds: 3),
    Duration(seconds: 6),
  ];

  bool _standsIn = false;
  int _tries = 0;

  @override
  KeptProfile? build() {
    final userId = ref.watch(currentUserIdProvider);
    if (userId == null) return null;
    final kept = ref.watch(keptProfileProvider(userId)).valueOrNull;
    final online = ref.watch(isOnlineNowProvider).valueOrNull;
    final own = ref.watch(playerProfileProvider(userId));
    final scheduler = ref.watch(retrySchedulerFactoryProvider)();
    ref.onDispose(scheduler.cancel);
    if (own.hasValue || kept == null) {
      _standsIn = false;
      return null;
    }
    if (online == false) {
      _standsIn = true;
      _tries = 0;
      return kept;
    }
    if (!_standsIn) return null;
    if (own.isLoading) return kept;
    if (_tries > _delays.length) {
      // There is a network, so the page says that the server does not answer.
      _standsIn = false;
      return null;
    }
    final delay = _tries == 0 ? Duration.zero : _delays[_tries - 1];
    _tries++;
    scheduler.schedule(
      delay,
      () => ref.read(profileAskedAgainProvider.notifier).ask(),
    );
    return kept;
  }
}

/// The player's place in the season for the instrument in use, as it was kept
/// while the kept profile is shown.
@riverpod
AsyncValue<GlobalLeaderboard> ownStanding(Ref ref) {
  final instrument = ref.watch(effectiveInstrumentContextProvider);
  final kept = ref.watch(shownKeptProfileProvider);
  final live = ref.watch(
    globalLeaderboardProvider(LeaderboardMode.tempo, '', instrument),
  );
  return switch (kept?.standing) {
    final standing? when kept?.instrument == instrument => AsyncData(standing),
    _ => live,
  };
}
