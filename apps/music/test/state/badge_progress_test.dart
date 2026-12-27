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

import 'package:flutter_test/flutter_test.dart';
import 'package:music/services/achievements_service.dart';
import 'package:music/state/achievements_notifier.dart';
import 'package:music/state/badge_progress.dart';

import '../support/profile_fixture.dart';

AchievementsView _view(List<AchievementBadgeView> badges) =>
    groupAchievements(badges, languageCode: 'en');

void main() {
  final view = _view(drawnBadges());

  test('counts the badges with at least one level', () {
    expect(badgeTiles(view), hasLength(16));
    expect(earnedBadgeCount(view), 7);
  });

  test('the nearest badges come first', () {
    expect(nextBadges(view).map((t) => t.id), [
      'regular',
      'virtuoso',
      'contender',
    ]);
    expect(nextBadges(view, count: 1).single.next!.threshold, 50);
  });

  test('all badges earned leaves nothing to come', () {
    final done = _view([
      for (final badge in drawnBadges())
        badge.copyWith(earned: true, value: badge.threshold),
    ]);
    expect(nextBadges(done), isEmpty);
  });

  test('the badges earned keep the order of the server', () {
    expect(earnedBadges(view).map((t) => t.id), [
      'first_performance',
      'performer',
      'repertoire',
      'regular',
      'streak',
      'first_note',
      'student',
    ]);
  });

  test('with too many badges earned, the latest are kept', () {
    final kept = earnedBadges(view, count: 1);
    expect(kept.single.id, 'student');
  });

  test('a total is told by a level not reached yet, never by a cap', () {
    expect(badgeMetric(view, 'days_played'), 31);
    expect(badgeMetric(view, 'distinct_pieces'), 14);
    expect(badgeMetric(view, 'unknown'), isNull);
    final done = _view([
      drawnBadges().first, // earned at 1: its value is capped
    ]);
    expect(badgeMetric(done, 'session_count'), isNull);
  });

  group('packFamilies', () {
    List<List<String>> names(List<List<BadgeRun>> rows) => [
      for (final row in rows)
        [for (final run in row) '${run.family.family}:${run.tiles.length}'],
    ];

    test('small families share a row', () {
      expect(names(packFamilies(view)), [
        ['play:4'],
        ['consistency:2', 'contribution:2'],
        ['ranking:3', 'learning:1'],
        ['curation:4'],
      ]);
    });

    test('a family larger than a row goes on without its title', () {
      final rows = packFamilies(view, columns: 3);
      expect(names(rows).take(2), [
        ['play:3'],
        ['play:1', 'consistency:2'],
      ]);
      expect(rows[0].first.isFirst, isTrue);
      expect(rows[1].first.isFirst, isFalse);
      expect(
        rows.expand((r) => r).fold<int>(0, (sum, r) => sum + r.tiles.length),
        16,
        reason: 'no badge is lost',
      );
    });
  });
}
