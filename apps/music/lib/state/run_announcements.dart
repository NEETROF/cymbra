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

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/achievements_service.dart';
import 'achievements_notifier.dart';
import 'curator_profile_notifier.dart';
import 'music_data_epoch.dart';
import 'session_notifier.dart';

part 'run_announcements.g.dart';

/// Something a run just brought, to announce in a window of its own.
sealed class RunAnnouncement {
  const RunAnnouncement();
}

/// A badge, and the next one of its series if there is one.
class BadgeAnnouncement extends RunAnnouncement {
  const BadgeAnnouncement(this.badge, {this.next});

  final AchievementBadgeView badge;
  final AchievementBadgeView? next;
}

class LevelAnnouncement extends RunAnnouncement {
  const LevelAnnouncement(this.level, {required this.points});

  final int level;

  /// Points earned since the beginning.
  final int points;
}

/// What is still to announce, oldest first.
///
/// Only a change between two loaded snapshots counts: a first load, a reload
/// after an error and a guest's failed read have no "before".
@riverpod
class RunAnnouncements extends _$RunAnnouncements {
  @override
  List<RunAnnouncement> build() {
    // A level or a badge that was erased is not announced any more.
    ref.watch(musicDataEpochProvider);
    ref.listen(curatorProfileProvider, (previous, next) {
      final before = previous?.valueOrNull?.level;
      final after = next.valueOrNull;
      if (before == null || after == null || after.level <= before) return;
      _add(LevelAnnouncement(after.level, points: after.lifetimePoints));
    });
    // A guest has no badges to ask for.
    if (!ref.watch(canUseOnlineServicesProvider)) return const [];
    ref.listen(achievementsProvider, (previous, next) {
      final before = previous?.valueOrNull;
      final after = next.valueOrNull;
      if (before == null || after == null) return;
      final had = {
        for (final tile in _tiles(before))
          for (final badge in tile.ladder)
            if (badge.earned) badge.key,
      };
      // Two steps of a series at once: the higher one says it all.
      for (final tile in _tiles(after)) {
        if (!tile.earned || had.contains(tile.badge.key)) continue;
        _add(BadgeAnnouncement(tile.badge, next: tile.next));
      }
    });
    return const [];
  }

  static Iterable<AchievementTileView> _tiles(AchievementsView view) =>
      view.families.expand((family) => family.tiles);

  void _add(RunAnnouncement announcement) => state = [...state, announcement];

  /// [announcement] has been seen.
  void done(RunAnnouncement announcement) => state = [
    for (final other in state)
      if (!identical(other, announcement)) other,
  ];
}
