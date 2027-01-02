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

import '../state/note_label.dart' show NoteFigure;
import 'course_manifest.dart';
import 'lesson_pitch.dart';
import 'lesson_rhythm.dart';

/// Notes enough to recognise a lesson.
const _most = 4;

/// The staff that stands for a lesson: the first one it shows, or else the notes
/// of its first exercise that has some. Null when it has none.
///
/// The notes to recognise by ear are left out: they are the answer.
StaffBlock? lessonOpening(List<CourseBlock> blocks) =>
    blocks.whereType<StaffBlock>().firstOrNull ??
    blocks.map(_staffOf).nonNulls.firstOrNull;

StaffBlock? _staffOf(CourseBlock block) => switch (block) {
  ReadPlayBlock(:final notes, :final clef, :final keyFifths) ||
  NameNoteBlock(
    :final notes,
    :final clef,
    :final keyFifths,
  ) => _quarters(notes, clef: clef, keyFifths: keyFifths),
  PlaceNoteBlock(:final targets, :final clef) => _quarters(targets, clef: clef),
  PlayKeyBlock(:final notes) => _quarters([
    for (final midi in notes) _written(midi),
  ]),
  RhythmTapBlock(:final pattern, :final beats, :final beatType) => StaffBlock(
    clef: LessonClef.treble,
    time: LessonTimeSig(beats, beatType),
    elements: [
      for (final figure in _firstBar(pattern, beats, beatType))
        LessonStaffElement(
          pitch: figure.rest ? null : const LessonPitch(6, 0, 4),
          fig: figure,
        ),
    ],
  ),
  _ => null,
};

StaffBlock? _quarters(
  List<LessonPitch> notes, {
  LessonClef? clef,
  int keyFifths = 0,
}) => notes.isEmpty
    ? null
    : StaffBlock(
        clef: clef ?? notes.first.nearestClef,
        keyFifths: keyFifths,
        elements: [
          for (final note in notes.take(_most))
            LessonStaffElement(
              pitch: note,
              fig: const RhythmFigure(NoteFigure.quarter),
            ),
        ],
      );

Iterable<RhythmFigure> _firstBar(
  List<RhythmFigure> pattern,
  int beats,
  int beatType,
) {
  var at = 0.0;
  return pattern.takeWhile((figure) {
    final first = at < beats;
    at += figure.beats(beatType);
    return first;
  }).toList();
}

/// A key of the piano, its black ones written with a sharp.
LessonPitch _written(int midi) {
  const degrees = [0, 0, 1, 1, 2, 3, 3, 4, 4, 5, 5, 6];
  const sharps = {1, 3, 6, 8, 10};
  final key = midi % 12;
  return LessonPitch(
    degrees[key],
    sharps.contains(key) ? 1 : 0,
    midi ~/ 12 - 1,
  );
}
