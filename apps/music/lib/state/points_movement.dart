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

import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../services/curator_rewards_service.dart';
import 'catalog_names.dart';

/// The ledger key of a stopped streak resumed with points.
const kStreakFreezeRewardKey = 'streak_freeze';

/// The ledger key of a piece opened for one day, spent before the pieces were
/// free.
const kDaySlotRewardKey = 'score_day_slot';

/// Says one movement of points in words: the piece when the server names it,
/// else what was done. Never a technical key.
///
/// [soundName] gives the name of the sound behind a reward key, when known.
String pointsMovementLabel(
  AppLocalizations l10n,
  RewardActivityView activity, {
  String? Function(String rewardKey)? soundName,
}) {
  final original = activity.title?.trim() ?? '';
  final title = original.isEmpty
      ? null
      : resolveCatalogName(
          activity.localizedNames,
          l10n.localeName,
          original,
          (name) => name.title,
        );
  final score = activity.scorePct?.floor();
  switch (activity.kind) {
    case 'performance':
      if (title == null) return l10n.curatorActivityPerformance;
      return score == null ? title : l10n.pointsMovePlayed(title, score);
    case 'practice':
      return title == null
          ? l10n.pointsMovePassagePlain
          : l10n.pointsMovePassage(title);
    case 'coverage' || 'honesty' || 'adjustment':
      return title == null
          ? l10n.pointsMoveReviewPlain
          : l10n.pointsMoveReview(title);
    case 'redeem':
      final key = activity.rewardKey;
      if (key == kStreakFreezeRewardKey) return l10n.pointsMoveStreak;
      if (key == kDaySlotRewardKey) return l10n.rewardActivityDaySlot;
      final sound = key == null ? null : soundName?.call(key);
      return sound == null
          ? l10n.pointsMoveUnlockedPlain
          : l10n.pointsMoveUnlocked(sound);
    default:
      return l10n.curatorActivityOther;
  }
}

/// The day of [date] seen from [now]: today, yesterday, a day of the week, then
/// the date.
String relativeDay(AppLocalizations l10n, DateTime date, DateTime now) {
  int day(DateTime d) =>
      DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;
  final locale = l10n.localeName;
  String capital(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
  return switch (day(now) - day(date)) {
    <= 0 => l10n.dateToday,
    1 => l10n.dateYesterday,
    < 7 => capital(DateFormat.EEEE(locale).format(date)),
    _ when date.year == now.year => DateFormat.MMMMd(locale).format(date),
    _ => DateFormat.yMMMMd(locale).format(date),
  };
}

/// The day of [date] in a list, as short as possible: "today", "yesterday", a day
/// of the week, then "12 Dec".
String shortDay(AppLocalizations l10n, DateTime date, DateTime now) {
  final locale = l10n.localeName;
  return switch (_daysBetween(date, now)) {
    <= 0 => l10n.dateToday.toLowerCase(),
    1 => l10n.dateYesterday.toLowerCase(),
    < 7 => DateFormat.EEEE(locale).format(date),
    _ when date.year == now.year => DateFormat.MMMd(locale).format(date),
    _ => DateFormat.yMMMd(locale).format(date),
  };
}

int _daysBetween(DateTime date, DateTime now) {
  int day(DateTime d) =>
      DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;
  return day(now) - day(date);
}

/// How [shortDay] names a day, for the words that come before it: `near` for
/// today and yesterday, `week` for the name of a day, else `far`.
String dayKind(DateTime date, DateTime now) =>
    switch (_daysBetween(date, now)) {
      <= 1 => 'near',
      < 7 => 'week',
      _ => 'far',
    };

/// The time of [date], as the language writes it: "6:40 PM", "18 h 40".
String shortTime(AppLocalizations l10n, DateTime date) =>
    (l10n.localeName == 'fr'
            ? DateFormat("H\u00a0'h'\u00a0mm", 'fr')
            : DateFormat.jm(l10n.localeName))
        .format(date);
