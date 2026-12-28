import 'course_manifest.dart';

/// The order in which the answers of [question] are shown, as indices of its
/// options.
///
/// The right answer is often written first, so the written order would give it
/// away. This one depends only on the question: the same in every language and
/// each time the lesson is taken.
List<int> shownAnswers(QuestionBlock question) {
  final count = question.options.length;
  final written = question.prompt['en'] ?? question.prompt.values.firstOrNull;
  final shift = (written ?? '').codeUnits.fold(
    0,
    (mixed, unit) => (mixed * 7 + unit) & 0xffff,
  );
  return [for (var i = 0; i < count; i++) (i + shift) % count];
}
