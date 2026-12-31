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
import 'package:music/courses/course_manifest.dart';
import 'package:music/courses/lesson_opening.dart';

StaffBlock? _opening(String blocks) => lessonOpening(
  parseCourseManifest(
    '{"schemaVersion": 2, "id": "c", "blocks": [$blocks]}',
  )!.blocks,
);

List<int?> _midi(StaffBlock? staff) => [
  for (final element in staff!.elements) element.pitch?.midi,
];

void main() {
  test('the staff of a lesson comes before its exercises', () {
    final staff = _opening(
      '{"type":"readPlay","notes":["C4"]},'
      '{"type":"staff","clef":"treble","elements":'
      '[{"p":"E4","fig":"half"}],"caption":{"en":"x"}}',
    );
    expect(_midi(staff), [64]);
  });

  test('without a staff, the notes of its first exercise, four at most', () {
    expect(_midi(_opening('{"type":"playKey","notes":[60, 61]}')), [60, 61]);
    expect(
      _midi(_opening('{"type":"readPlay","notes":["C4","D4","E4","F4","G4"]}')),
      [60, 62, 64, 65],
    );
    expect(
      _midi(_opening('{"type":"placeNote","clef":"bass","targets":["G2"]}')),
      [43],
    );
  });

  test('of a rhythm, only the first bar', () {
    final staff = _opening(
      '{"type":"rhythmTap","beats":2,"beatType":4,"pattern":['
      '{"fig":"quarter"},{"fig":"quarter","rest":true},{"fig":"half"}]}',
    );
    expect(_midi(staff), [71, null]);
    expect(staff!.time, const LessonTimeSig(2, 4));
  });

  test('what is to be recognised by ear is not given away', () {
    expect(
      _opening(
        '{"type":"text","text":{"en":"x"}},'
        '{"type":"earChoice","notes":["C4","E4"],"answerId":"a","choices":'
        '[{"id":"a","label":{"en":"a"}},{"id":"b","label":{"en":"b"}}]}',
      ),
      isNull,
    );
  });
}
