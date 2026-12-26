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
import 'package:music/state/post_play_rating_core.dart';

void main() {
  group('shouldPromptRating', () {
    bool prompt({
      bool signedIn = true,
      String? catalogId = 'c1',
      RatedState rated = RatedState.notRated,
      bool declined = false,
    }) => shouldPromptRating(
      signedIn: signedIn,
      catalogId: catalogId,
      rated: rated,
      declined: declined,
    );

    test('prompts when every term holds', () {
      expect(prompt(), isTrue);
    });

    test('each term individually suppresses', () {
      expect(prompt(signedIn: false), isFalse);
      expect(prompt(catalogId: null), isFalse); // bundled / contributed score
      expect(prompt(rated: RatedState.rated), isFalse);
      expect(prompt(declined: true), isFalse);
    });

    test('an unknown rated state suppresses (fail-closed)', () {
      expect(prompt(rated: RatedState.unknown), isFalse);
    });
  });

  group('rememberDeclined', () {
    test('appends in order and does not mutate the input', () {
      const start = <String>['a', 'b'];
      final next = rememberDeclined(start, 'c');
      expect(next, ['a', 'b', 'c']);
      expect(start, ['a', 'b']);
    });

    test('re-offering an id moves it to the end instead of duplicating', () {
      expect(rememberDeclined(['a', 'b', 'c'], 'a'), ['b', 'c', 'a']);
    });

    test('trims the oldest entries at the cap', () {
      final full = [for (var i = 0; i < 5; i++) 'id$i'];
      expect(rememberDeclined(full, 'new', max: 5), [
        'id1',
        'id2',
        'id3',
        'id4',
        'new',
      ]);
      // Already-present ids do not grow the list, so nothing is trimmed.
      expect(rememberDeclined(full, 'id0', max: 5).length, 5);
    });

    test('the default cap keeps the persisted value bounded', () {
      var offered = <String>[];
      for (var i = 0; i < kRatingPromptMemoryMax + 50; i++) {
        offered = rememberDeclined(offered, 'id$i');
      }
      expect(offered.length, kRatingPromptMemoryMax);
      expect(offered.last, 'id${kRatingPromptMemoryMax + 49}');
      expect(offered.first, 'id50'); // the first 50 fell off
    });
  });
}
