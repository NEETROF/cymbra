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
import 'package:music/state/daily_session_core.dart';

const _day = '2026-12-31';

DoneActivity _done(ActivityKind kind, String id) =>
    (kind: kind, id: id, day: _day, at: 1);

String _short(List<PlannedActivity> day) => [
  for (final a in day) '${a.kind.name[0]}:${a.id}${a.done ? '+' : ''}',
].join(' ');

String _compose({
  List<DoneActivity> done = const [],
  List<String> lessons = const [],
  List<String> pieces = const [],
  List<String>? reviews = const [],
}) => _short(
  composeDay(done: done, lessons: lessons, pieces: pieces, reviews: reviews),
);

void main() {
  test('a day of the player is written the same everywhere', () {
    expect(localDayOf(DateTime(2027, 1, 2, 23, 59)), '2027-01-02');
    expect(dayNumber('2027-01-01'), dayNumber('2026-12-31') + 1);
  });

  group('composeDay', () {
    test('a lesson, a piece and a review', () {
      expect(
        _compose(lessons: ['l1', 'l2'], pieces: ['p1', 'p2'], reviews: ['r1']),
        'l:l1 p:p1 r:r1',
      );
    });

    test('the very first day has three lessons', () {
      expect(_compose(lessons: ['l1', 'l2', 'l3', 'l4']), 'l:l1 l:l2 l:l3');
    });

    test('the first day stays the same as it is done', () {
      expect(
        _compose(
          done: [_done(ActivityKind.lesson, 'l1')],
          lessons: ['l2', 'l3', 'l4'],
        ),
        'l:l1+ l:l2 l:l3',
      );
    });

    test('two pieces and a review once every lesson is done', () {
      expect(
        _compose(pieces: ['p1', 'p2', 'p3'], reviews: ['r1', 'r2']),
        'p:p1 p:p2 r:r1',
      );
    });

    test('the last lesson, once done, keeps its place', () {
      expect(
        _compose(
          done: [_done(ActivityKind.lesson, 'l9')],
          pieces: ['p1', 'p2'],
          reviews: ['r1'],
        ),
        'l:l9+ p:p1 r:r1',
      );
    });

    test('what was done elsewhere ticks its activity', () {
      expect(
        _compose(
          done: [_done(ActivityKind.piece, 'p2')],
          lessons: ['l1'],
          pieces: ['p1', 'p2'],
          reviews: ['r1'],
        ),
        'l:l1 p:p2+ r:r1',
      );
    });

    test('a review not known yet is left out, not replaced', () {
      expect(
        _compose(lessons: ['l1', 'l2'], pieces: ['p1'], reviews: null),
        'l:l1 p:p1',
      );
    });

    test('fewer than three when nothing else is left', () {
      expect(_compose(reviews: ['r1']), 'r:r1');
      expect(_compose(), '');
    });
  });

  group('reviewsOf', () {
    const blocks = [
      ['a1', 'a2'],
      ['b1', 'b2'],
    ];

    test('comes from the last block done, turning with the day', () {
      final one = reviewsOf(
        blocks: blocks,
        doneBefore: {'a1', 'a2', 'b1'},
        day: '2026-12-30',
      );
      final next = reviewsOf(
        blocks: blocks,
        doneBefore: {'a1', 'a2', 'b1'},
        day: '2026-12-31',
      );
      expect(one.toSet(), {'a1', 'a2'});
      expect(next.first, isNot(one.first));
    });

    test('comes from the lessons done when no block is', () {
      expect(reviewsOf(blocks: blocks, doneBefore: {'a1'}, day: _day), ['a1']);
    });

    test('is empty before any lesson', () {
      expect(reviewsOf(blocks: blocks, doneBefore: {}, day: _day), isEmpty);
    });
  });

  test('the time played is told in whole minutes left, one at least', () {
    for (final (seconds, minutes, share) in const [
      (0, 3, 0.0),
      (60, 2, 1 / 3),
      (61, 2, 61 / 180),
      (175, 1, 175 / 180),
      (180, 1, 1.0),
      (400, 1, 1.0),
    ]) {
      final played = Duration(seconds: seconds);
      expect(minutesLeft(played), minutes, reason: '$seconds');
      expect(shareOfPractice(played), closeTo(share, .0001));
    }
  });
}
