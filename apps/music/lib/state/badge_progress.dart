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

import 'achievements_notifier.dart';

/// What the profile says about the badges, derived from the server's list. The
/// app keeps no list of badges of its own.

/// Every badge of [view], in the server's order.
Iterable<AchievementTileView> badgeTiles(AchievementsView view) =>
    view.families.expand((family) => family.tiles);

/// How many badges have at least one level earned.
int earnedBadgeCount(AchievementsView view) =>
    badgeTiles(view).where((tile) => tile.earned).length;

/// The [count] badges nearest to be earned. Those not started come last, in the
/// server's order.
List<AchievementTileView> nextBadges(AchievementsView view, {int count = 3}) {
  final open = [
    for (final tile in badgeTiles(view))
      if (tile.next != null) tile,
  ];
  final order = {for (final (index, tile) in open.indexed) tile: index};
  open.sort((a, b) {
    final byProgress = b.next!.progress.compareTo(a.next!.progress);
    return byProgress != 0 ? byProgress : order[a]!.compareTo(order[b]!);
  });
  return open.take(count).toList();
}

/// The badges earned, at most [count]: the latest ones when there are more, in
/// the server's order.
List<AchievementTileView> earnedBadges(AchievementsView view, {int count = 7}) {
  final earned = [
    for (final tile in badgeTiles(view))
      if (tile.earned) tile,
  ];
  if (earned.length <= count) return earned;
  final epoch = DateTime.fromMillisecondsSinceEpoch(0);
  final latest = [...earned]
    ..sort(
      (a, b) =>
          (b.badge.earnedAt ?? epoch).compareTo(a.badge.earnedAt ?? epoch),
    );
  final kept = latest.take(count).toSet();
  return earned.where(kept.contains).toList();
}

/// The player's total for [metric], or null when the list does not tell it: the
/// server stops counting at the threshold of a badge once it is earned.
int? badgeMetric(AchievementsView view, String metric) {
  for (final tile in badgeTiles(view)) {
    for (final badge in tile.ladder) {
      if (badge.metric == metric && !badge.earned) return badge.value;
    }
  }
  return null;
}

/// Some badges of one family, placed on a row of the grid.
typedef BadgeRun = ({
  AchievementFamilyView family,
  List<AchievementTileView> tiles,

  /// The first row of the family, which carries its title.
  bool isFirst,
});

/// Places the families on rows of [columns] badges, as drawn: a row starts with
/// the next family, then takes the following ones that still fit whole.
List<List<BadgeRun>> packFamilies(
  AchievementsView view, {
  int columns = 4,
  bool share = true,
}) {
  final waiting = [...view.families];
  final rows = <List<BadgeRun>>[];
  while (waiting.isNotEmpty) {
    final family = waiting.removeAt(0);
    final tiles = family.tiles;
    for (var at = 0; at < tiles.length; at += columns) {
      final end = (at + columns).clamp(0, tiles.length);
      rows.add([
        (family: family, tiles: tiles.sublist(at, end), isFirst: at == 0),
      ]);
    }
    if (!share) continue;
    var free = (columns - tiles.length % columns) % columns;
    for (final other in [...waiting]) {
      if (other.tiles.length > free) continue;
      waiting.remove(other);
      rows.last.add((family: other, tiles: other.tiles, isFirst: true));
      free -= other.tiles.length;
    }
  }
  return rows;
}
