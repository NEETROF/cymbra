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
import 'package:music/state/countdown.dart';

void main() {
  group('countdownLabel', () {
    test('starts at 3 and counts down one digit per second', () {
      expect(countdownLabel(kCountdownStartMs), '3');
      expect(countdownLabel(2001), '3');
      expect(countdownLabel(2000), '2');
      expect(countdownLabel(1001), '2');
      expect(countdownLabel(1000), '1');
      expect(countdownLabel(1), '1');
    });

    test('shows nothing once it is over', () {
      expect(countdownLabel(0), isNull);
      expect(countdownLabel(-10), isNull);
    });
  });
}
