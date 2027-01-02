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

import 'dart:math' as math;

import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';

import '../painters/lesson_keyboard_painter.dart';
import '../painters/piano_layout.dart';
import '../state/note_label.dart' show NoteName;
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import 'lesson_frame.dart' show lessonNoteName;

/// The keyboard of a lesson: two octaves of large keys, more only when the
/// notes asked for need it.
///
/// A hinted key is outlined and **breathes** three times when it appears, which
/// says "press here" without a word, then rests.
class LessonKeyboard extends StatefulWidget {
  const LessonKeyboard({
    super.key,
    required this.rangeTargets,
    this.hinted = const {},
    this.selected = const {},
    this.correct = const {},
    this.wrong = const {},
    this.labels = const {},
    this.onKeyDown,
    this.paintKey,
  });

  /// Every pitch the exercise may ask for. The keys shown stay the same for
  /// the whole exercise.
  final Iterable<int> rangeTargets;

  final Set<int> hinted;
  final Set<int> selected;
  final Set<int> correct;
  final Set<int> wrong;

  /// Names written on the keys.
  final Map<int, String> labels;
  final ValueChanged<int>? onKeyDown;

  /// Key put on the drawing, so each exercise keeps its test finder.
  final Key? paintKey;

  /// Two octaves, longer when the targets are further apart.
  ///
  /// Middle C is taught as the C nearest the middle, so the keys shown keep it
  /// there whenever they can: from the C under it, or from the F when the
  /// targets go up to the E above the next C. Elsewhere they start on the C at
  /// or under the lowest target.
  static ({int low, int high}) rangeFor(Iterable<int> targets) {
    final lowest = targets.isEmpty ? 60 : targets.reduce(math.min);
    final highest = targets.isEmpty ? 60 : targets.reduce(math.max);
    for (final (low, high) in const [(48, 71), (53, 76)]) {
      if (lowest >= low && highest <= high) return (low: low, high: high);
    }
    var low = lowest == 60 ? 48 : lowest - lowest % 12;
    var high = low + 23;
    while (high < highest) {
      high += 12;
    }
    // Both ends of a real piano: A0 and C8.
    if (high > 108) {
      high = 108;
      low = math.min(low, 84);
    }
    return (low: math.max(low, 21), high: high);
  }

  @override
  State<LessonKeyboard> createState() => _LessonKeyboardState();
}

class _LessonKeyboardState extends State<LessonKeyboard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
  );

  /// Invalidates a running burst when a newer one starts (or we dispose).
  int _burstGen = 0;

  late final ({int low, int high}) _range = LessonKeyboard.rangeFor(
    widget.rangeTargets,
  );

  @override
  void initState() {
    super.initState();
    if (widget.hinted.isNotEmpty) _runBurst();
  }

  @override
  void didUpdateWidget(LessonKeyboard old) {
    super.didUpdateWidget(old);
    if (!setEquals(old.hinted, widget.hinted) && widget.hinted.isNotEmpty) {
      _runBurst();
    }
  }

  @override
  void dispose() {
    _burstGen++;
    _pulse.dispose();
    super.dispose();
  }

  /// Three breathing cycles, then rest: finite by design, so the cue draws the
  /// eye without turning into a permanent blink (and tests can settle).
  Future<void> _runBurst() async {
    final gen = ++_burstGen;
    _pulse.value = 0;
    // Shortened by the system, the breathing would be a flicker. Not read from
    // the context: a burst starts as the keyboard is created.
    final still = WidgetsBinding
        .instance
        .platformDispatcher
        .accessibilityFeatures
        .disableAnimations;
    if (still) return;
    for (var i = 0; i < 3; i++) {
      if (!mounted || gen != _burstGen) return;
      await _pulse.animateTo(1, curve: Curves.easeInOut);
      if (!mounted || gen != _burstGen) return;
      await _pulse.animateBack(0, curve: Curves.easeInOut);
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final layout = PianoLayout(
        lowPitch: _range.low,
        highPitch: _range.high,
        width: constraints.maxWidth,
      );
      final height = constraints.maxHeight;
      final onKeyDown = widget.onKeyDown;
      return Listener(
        onPointerDown: (e) {
          final pitch = layout.pitchAt(e.localPosition, height);
          if (pitch != null) onKeyDown?.call(pitch);
        },
        child: AnimatedBuilder(
          animation: _pulse,
          builder: (context, _) => CustomPaint(
            key: widget.paintKey,
            size: Size(constraints.maxWidth, height),
            painter: LessonKeyboardPainter(
              tokens: context.tokens.onPaper,
              layout: layout,
              compact: context.metrics.compact,
              // Copied: the exercises change their sets in place.
              hinted: {...widget.hinted},
              selected: {...widget.selected},
              correct: {...widget.correct},
              wrong: {...widget.wrong},
              labels: widget.labels,
              pulse: _pulse.value,
              nameOf: (pitch) => lessonKeyName(context, pitch),
              onKey: onKeyDown,
            ),
          ),
        ),
      );
    },
  );
}

/// The name of a key with no written note to spell it: a black key is a sharp,
/// or a flat when [flat].
String lessonKeyName(BuildContext context, int pitch, {bool flat = false}) {
  const degrees = [0, 0, 1, 1, 2, 3, 3, 4, 4, 5, 5, 6];
  final semitone = pitch % 12;
  final black = PianoLayout.isBlack(pitch);
  return lessonNoteName(
    context,
    black && flat
        ? NoteName(degrees[semitone + 1], -1)
        : NoteName(degrees[semitone], black ? 1 : 0),
  );
}
