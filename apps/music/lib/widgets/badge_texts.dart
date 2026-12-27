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

import 'package:flutter/material.dart';

import '../components/badge_seal.dart';
import '../l10n/gen/app_localizations.dart';
import '../services/achievements_service.dart';
import '../state/achievements_notifier.dart';

/// A quantity of what [badge] counts, such as "19 days". A count this version
/// does not know keeps its number alone.
String badgeAmount(
  AppLocalizations l10n,
  AchievementBadgeView badge,
  int count, {
  bool long = false,
}) => long
    ? l10n.badgeAmountLong(badge.metric, count)
    : l10n.badgeAmount(badge.metric, count);

/// What is left before [badge], such as "19 days of playing to go".
String badgeRemaining(
  AppLocalizations l10n,
  AchievementBadgeView badge, {
  bool long = true,
}) => l10n.badgeLeft(
  badgeAmount(
    l10n,
    badge,
    (badge.threshold - badge.value).clamp(0, badge.threshold),
    long: long,
  ),
);

/// The family title, in the player's language. A family this version does not
/// know falls back to its key.
String badgeFamilyLabel(AppLocalizations l10n, String family) =>
    switch (family) {
      'play' => l10n.achievementFamilyPlay,
      'consistency' => l10n.achievementFamilyConsistency,
      'ranking' => l10n.achievementFamilyRanking,
      'contribution' => l10n.achievementFamilyContribution,
      'curation' => l10n.achievementFamilyCuration,
      'learning' => l10n.achievementFamilyLearning,
      _ => family,
    };

/// The seal of [tile]: closed once earned, off while nothing is done. With
/// [towardsNext] it shows the way to the next level instead.
class TileSeal extends StatelessWidget {
  const TileSeal(
    this.tile, {
    super.key,
    required this.size,
    this.towardsNext = false,
  });

  final AchievementTileView tile;
  final double size;
  final bool towardsNext;

  @override
  Widget build(BuildContext context) {
    final next = tile.next;
    final open = next != null && (towardsNext || !tile.earned);
    return BadgeSeal(
      badgeId: tile.id,
      size: size,
      locked: !tile.earned && (next?.value ?? 0) <= 0,
      progress: open ? next.progress : null,
    );
  }
}
