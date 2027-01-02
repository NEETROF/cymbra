import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:music/courses/course_manifest.dart';
import 'package:music/painters/piano_layout.dart';
import 'package:music/widgets/lesson_keyboard.dart';

void main() {
  /// The C nearest the middle of the keys shown for [targets].
  int middleC(Iterable<int> targets) {
    final range = LessonKeyboard.rangeFor(targets);
    expect(PianoLayout.isBlack(range.low), isFalse);
    expect(PianoLayout.isBlack(range.high), isFalse);
    for (final target in targets) {
      expect(target, inInclusiveRange(range.low, range.high));
    }
    final layout = PianoLayout(
      lowPitch: range.low,
      highPitch: range.high,
      width: 100,
    );
    double away(int pitch) => (layout.centerX(pitch) - 50).abs();
    return [
      for (var pitch = range.low; pitch <= range.high; pitch++)
        if (pitch % 12 == 0) pitch,
    ].reduce((a, b) => away(a) <= away(b) ? a : b);
  }

  test('in every shipped exercise that asks for it, middle C is the C nearest '
      'the middle', () {
    var asked = 0;
    for (final file
        in Directory('../../backend/content/courses')
            .listSync()
            .whereType<File>()
            .where((file) => file.path.endsWith('.json'))) {
      final doc = jsonDecode(file.readAsStringSync()) as Map;
      final lesson = parseCourseManifest(jsonEncode(doc['content']))!;
      for (final block in lesson.blocks) {
        final targets = switch (block) {
          PlayKeyBlock(:final notes) => notes,
          ReadPlayBlock(:final notes) ||
          BuildChordBlock(:final notes) => [for (final n in notes) n.midi],
          _ => const <int>[],
        };
        if (!targets.contains(60)) continue;
        asked++;
        expect(middleC(targets), 60, reason: '${lesson.id}: $targets');
      }
    }
    expect(asked, greaterThan(15));
  });

  test('two octaves are enough up to the E above the next C', () {
    expect(LessonKeyboard.rangeFor(const []), (low: 48, high: 71));
    expect(LessonKeyboard.rangeFor(const [60, 71]), (low: 48, high: 71));
    expect(LessonKeyboard.rangeFor(const [60, 76]), (low: 53, high: 76));
    expect(middleC(const [60, 81]), 60);
  });

  test('away from middle C, from the C under the lowest key to the ends of a '
      'piano', () {
    expect(LessonKeyboard.rangeFor(const [78]), (low: 72, high: 95));
    expect(LessonKeyboard.rangeFor(const [43]), (low: 36, high: 59));
    expect(LessonKeyboard.rangeFor(const [21]), (low: 21, high: 35));
    expect(LessonKeyboard.rangeFor(const [108]), (low: 84, high: 108));
  });
}
