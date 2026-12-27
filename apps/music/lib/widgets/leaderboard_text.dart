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

import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../state/global_leaderboard.dart';
import '../state/leaderboard.dart';

/// How the rankings write their figures, in the language of the app.
class LeaderboardText {
  LeaderboardText.of(BuildContext context)
    : l10n = AppLocalizations.of(context),
      _locale = Localizations.localeOf(context).toString();

  final AppLocalizations l10n;
  final String _locale;

  /// A season score: one decimal keeps a close race readable.
  String points(double score) => NumberFormat('0.0', _locale).format(score);

  /// The same with its unit.
  String pointsWithUnit(double score) =>
      l10n.globalLeaderboardScore(points(score));

  /// The score of a piece, out of a hundred.
  String percent(double subscore) =>
      NumberFormat.percentPattern(_locale).format(subscore.round() / 100);

  /// "34th", in the language of the app.
  String place(int rank) => switch (_locale.split(RegExp('[_-]')).first) {
    'fr' => rank == 1 ? '1er' : '${rank}e',
    'es' => '$rank.º',
    'it' => '$rankº',
    _ => '$rank${_englishSuffix(rank)}',
  };

  /// "34th of 212".
  String placeOf(int rank, int total) =>
      l10n.leaderboardPlace(place(rank), '$total');

  /// "Season of 2 Nov", the day it opened where the player is. Falls back to
  /// the identifier when it is not a day.
  String season(String id) {
    final start = seasonStart(id);
    return l10n.communitySeasonPast(
      start == null ? id : DateFormat.MMMd(_locale).format(start),
    );
  }

  String mode(LeaderboardMode mode) => switch (mode) {
    LeaderboardMode.tempo => l10n.leaderboardModeFree,
    LeaderboardMode.reaction => l10n.leaderboardModeWait,
  };

  /// The name on a row, marked when it is the player reading it.
  String name(String? label, {required bool isPlayer}) {
    final name = label ?? l10n.leaderboardAnonymous;
    return isPlayer ? '$name (${l10n.leaderboardYou})' : name;
  }

  static String _englishSuffix(int rank) => switch ((rank % 100, rank % 10)) {
    (11 || 12 || 13, _) => 'th',
    (_, 1) => 'st',
    (_, 2) => 'nd',
    (_, 3) => 'rd',
    _ => 'th',
  };
}
