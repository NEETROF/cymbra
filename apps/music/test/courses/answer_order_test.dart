import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:music/courses/answer_order.dart';
import 'package:music/courses/course_manifest.dart';

void main() {
  QuestionBlock question(Map<String, String> prompt, int options) =>
      CourseBlock.question(
            prompt: prompt,
            options: [
              for (var i = 0; i < options; i++) {'en': '$i'},
            ],
            answerIndex: 0,
          )
          as QuestionBlock;

  test('every answer is shown once, whatever the question', () {
    for (final prompt in ['', 'a', 'b', 'c', 'How long is a half note?']) {
      expect(shownAnswers(question({'en': prompt}, 3))..sort(), [
        0,
        1,
        2,
      ], reason: prompt);
    }
    expect(shownAnswers(question(const {}, 2)), [0, 1]);
  });

  test('in the lessons that ship, the right answer changes place', () {
    final places = <int, int>{};
    for (final file
        in Directory('../../backend/content/courses')
            .listSync()
            .whereType<File>()
            .where((file) => file.path.endsWith('.json'))) {
      final doc = jsonDecode(file.readAsStringSync()) as Map;
      final lesson = parseCourseManifest(jsonEncode(doc['content']))!;
      for (final block in lesson.blocks.whereType<QuestionBlock>()) {
        final place = shownAnswers(block).indexOf(block.answerIndex);
        places.update(place, (n) => n + 1, ifAbsent: () => 1);
      }
    }
    final all = places.values.reduce((a, b) => a + b);
    expect(places[0]! / all, inInclusiveRange(.3, .6), reason: '$places');
    expect(places.keys, containsAll([0, 1, 2]));
  });
}
