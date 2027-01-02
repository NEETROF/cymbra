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

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../courses/course_manifest.dart' show LessonStaffElement;
import '../courses/lesson_pitch.dart';
import '../courses/lesson_rhythm.dart';
import '../courses/lesson_sounder.dart';
import '../layout/device_class.dart';
import '../painters/lesson_grand_staff_painter.dart';
import '../painters/lesson_staff_painter.dart';
import '../services/audio_service.dart';
import '../services/midi_service.dart';
import '../src/rust/api/midi.dart' show MidiEvent, MidiEventKind;
import '../state/note_label.dart' show NoteFigure;
import '../state/placement_core.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import 'lesson_frame.dart';
import 'lesson_keyboard.dart';
import 'lesson_staff.dart';
import 'state_timers.dart';

/// Notes to read and play once, for the placement test: on one staff, or on two
/// for both hands. Nothing is named nor explained, and one mistake too many ends
/// it without a word.
///
/// Drawings: `Refonte-test-notes-*`, `Refonte-test-deux-mains-*`,
/// `Refonte-test-alterations-*`.
class PlacementNotesView extends ConsumerStatefulWidget {
  const PlacementNotesView({
    super.key,
    required this.prompt,
    required this.chords,
    required this.onJudged,
  });

  final String prompt;
  final List<PlacementChord> chords;

  /// Called once, with whether the exercise is passed.
  final ValueChanged<bool> onJudged;

  @override
  ConsumerState<PlacementNotesView> createState() => _PlacementNotesViewState();
}

class _PlacementNotesViewState extends ConsumerState<PlacementNotesView>
    with StateTimers {
  late final LessonSounder _sounder;
  late final StreamSubscription<MidiEvent> _instrument;

  /// The chord to play now, and the staves whose note was found.
  int _index = 0;
  final Set<LessonClef> _found = {};

  /// The last notes found stay lit until the next one.
  List<LessonPitch> _lit = const [];
  final Set<int> _wrong = {};
  int _mistakes = 0;
  bool _over = false;

  @override
  void initState() {
    super.initState();
    _sounder = LessonSounder(ref.read(audioServiceProvider));
    _instrument = ref.read(midiServiceProvider).events().listen((e) {
      if (e.kind == MidiEventKind.noteOn && e.velocity > 0) _play(e.pitch);
    });
  }

  @override
  void dispose() {
    _instrument.cancel();
    _sounder.dispose();
    super.dispose();
  }

  void _tap(int pitch) {
    // An instrument already sounds by itself.
    if (!_over) _sounder.tap(pitch);
    _play(pitch);
  }

  void _play(int pitch) {
    if (_over) return;
    final chord = widget.chords[_index];
    final hand = [
      for (final MapEntry(key: clef, value: note) in chord.entries)
        if (note.midi == pitch) clef,
    ].firstOrNull;
    if (hand == null) return _miss(pitch);
    // The same key again, while the other hand is awaited.
    if (_found.contains(hand)) return;
    setState(() {
      _lit = [if (_found.isNotEmpty) ..._lit, chord[hand]!];
      _found.add(hand);
      if (_found.length < chord.length) return;
      _found.clear();
      _index++;
    });
    if (_index == widget.chords.length) _end(passed: true);
  }

  void _miss(int pitch) {
    setState(() => _wrong.add(pitch));
    after(const Duration(milliseconds: 260), () {
      setState(() => _wrong.remove(pitch));
    });
    if (++_mistakes > forgivenMistakes) _end(passed: false);
  }

  void _end({required bool passed}) {
    _over = true;
    // The last key is seen before the next exercise.
    after(const Duration(milliseconds: 450), () => widget.onJudged(passed));
  }

  bool get _twoHands => widget.chords.first.length > 1;

  List<LessonStaffElement> _elements(LessonClef clef) => [
    for (final (i, chord) in widget.chords.indexed)
      LessonStaffElement(
        pitch: chord[clef],
        // Both hands end on a longer note.
        fig: _twoHands && i == widget.chords.length - 1
            ? const RhythmFigure(NoteFigure.half)
            : const RhythmFigure(NoteFigure.quarter),
      ),
  ];

  bool _isFound(LessonClef clef, int chord) =>
      chord < _index || (chord == _index && _found.contains(clef));

  @override
  Widget build(BuildContext context) => LessonFrame(
    prompt: widget.prompt,
    body: Builder(builder: _twoHands ? _staves : _staff),
    answerKind: LessonAnswerKind.keyboard,
    answer: LessonKeyboard(
      paintKey: const Key('placement-keyboard'),
      rangeTargets: [
        for (final chord in widget.chords)
          for (final note in chord.values) note.midi,
      ],
      correct: {for (final note in _lit) note.midi},
      wrong: _wrong,
      labels: {
        for (final note in _lit) note.midi: lessonNoteName(context, note.name),
      },
      onKeyDown: _tap,
    ),
  );

  Widget _staff(BuildContext context) => Padding(
    // Clear of the button of a phone.
    padding: EdgeInsets.only(bottom: context.metrics.compact ? 40 : 0),
    child: LessonStaff(
      clef: LessonClef.treble,
      elements: _elements(LessonClef.treble),
      scale: LessonStaffScale.row,
      marks: {
        for (var i = 0; i < widget.chords.length; i++)
          if (_isFound(LessonClef.treble, i)) i: StaffMark.right,
      },
    ),
  );

  Widget _staves(BuildContext context) {
    final tokens = context.tokens;
    final (width, space, down) = switch (drawnFormatOf(context)) {
      DeviceClass.phone => (440.0, 10.0, 0.0),
      _ => (772.0, 24.0, 40.0),
    };
    return Padding(
      padding: EdgeInsets.only(top: down),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(
            math.min(width, constraints.maxWidth - 56),
            constraints.maxHeight,
          );
          return Center(
            child: CustomPaint(
              size: size,
              painter: LessonGrandStaffPainter(
                tokens: tokens,
                maxSpace: space,
                // Room after the last note.
                slots: widget.chords.length + 1,
                size: size,
                staffOf: (clef, geometry) => LessonStaffPainter(
                  tokens: tokens,
                  geometry: geometry,
                  clef: clef,
                  elements: _elements(clef),
                  colors: {
                    for (var i = 0; i < widget.chords.length; i++)
                      if (_isFound(clef, i)) i: tokens.success,
                  },
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
