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

import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/services/curator_rewards_service.dart';
import 'package:music/state/catalog_names.dart';
import 'package:music/state/points_movement.dart';

RewardActivityView _move(
  String kind, {
  String? title,
  double? scorePct,
  String? rewardKey,
  Map<String, LocalizedName> names = const {},
}) => RewardActivityView(
  kind: kind,
  amount: 5,
  createdAt: DateTime(2026, 12, 10),
  title: title,
  scorePct: scorePct,
  rewardKey: rewardKey,
  localizedNames: names,
);

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final fr = lookupAppLocalizations(const Locale('fr'));
  setUpAll(initializeDateFormatting);

  group('with the title of the piece', () {
    test('a piece played says its score', () {
      expect(
        pointsMovementLabel(
          en,
          _move('performance', title: 'Ode to Joy', scorePct: 94.9),
        ),
        'Ode to Joy, 94%',
      );
      expect(
        pointsMovementLabel(en, _move('performance', title: 'Ode to Joy')),
        'Ode to Joy',
      );
    });

    test('a passage and a rating name the piece', () {
      expect(
        pointsMovementLabel(en, _move('practice', title: 'Minuet')),
        'Passage: Minuet',
      );
      for (final kind in ['coverage', 'honesty', 'adjustment']) {
        expect(
          pointsMovementLabel(en, _move(kind, title: 'Minuet')),
          'Rating of Minuet',
        );
      }
    });

    test('the title follows the language of the player', () {
      final move = _move(
        'practice',
        title: 'An die Freude',
        names: const {'fr': LocalizedName(title: 'Ode à la joie')},
      );
      expect(pointsMovementLabel(fr, move), 'Passage : Ode à la joie');
      expect(pointsMovementLabel(en, move), 'Passage: An die Freude');
    });
  });

  test('without a title, the plain words are used', () {
    String label(String kind, {String? title, String? rewardKey}) =>
        pointsMovementLabel(
          en,
          _move(kind, title: title, rewardKey: rewardKey),
        );
    expect(label('performance'), 'Piece played');
    expect(label('performance', title: '  '), 'Piece played');
    expect(label('practice'), 'Passage practised');
    expect(label('coverage'), 'Score rated');
    expect(label('something_new'), 'Points earned');
  });

  test('a debit says what was bought, never a technical key', () {
    String label(String? key, [String? Function(String)? soundName]) =>
        pointsMovementLabel(
          en,
          _move('redeem', rewardKey: key),
          soundName: soundName,
        );
    expect(label(kStreakFreezeRewardKey), 'Streak resumed');
    expect(label(kDaySlotRewardKey), en.rewardActivityDaySlot);
    expect(label('sf_x', (_) => 'Grand piano'), 'Grand piano unlocked');
    expect(label('sf_x', (_) => null), 'Sound unlocked');
    expect(label(null), 'Sound unlocked');
  });

  test('a date is said the way a person would', () {
    final now = DateTime(2026, 12, 10, 1);
    String day(DateTime date) => relativeDay(en, date, now);
    expect(day(DateTime(2026, 12, 10)), 'Today');
    expect(day(DateTime(2026, 12, 9, 23, 59)), 'Yesterday');
    expect(day(DateTime(2026, 12, 8)), 'Tuesday');
    expect(day(DateTime(2026, 12, 3)), 'December 3');
    expect(day(DateTime(2025, 12, 3)), 'December 3, 2025');
    expect(relativeDay(fr, DateTime(2026, 12, 8), now), 'Mardi');
  });
}
