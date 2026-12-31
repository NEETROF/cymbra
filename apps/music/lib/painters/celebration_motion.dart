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

import 'package:flutter/animation.dart';

/// What the end of a lesson is also the end of.
enum LessonMilestone { lesson, unit, path }

/// How long a celebration lasts. Past it, the picture stays still.
const celebrationTime = Duration(seconds: 2);

/// How far between [start] and [start] + [length] milliseconds [ms] is, 0 to 1.
double _between(double ms, double start, double length) =>
    ((ms - start) / length).clamp(0.0, 1.0);

/// Up and down again.
double _hop(double share) => math.sin(math.pi * share);

/// What the staff of a finished lesson looks like [ms] after its end: the note
/// takes its colour and the lines vibrate like strings. At the end of a unit the
/// notes then hop in turn, and a double bar closes the staff.
///
/// Drawings: `Refonte-lecon-finie-mouvement-*`, `Refonte-chapitre-fini-*`.
class StaffMotion {
  const StaffMotion(this.ms, this.milestone);

  final double ms;
  final LessonMilestone milestone;

  bool get _isLesson => milestone == LessonMilestone.lesson;

  /// Whether the finished lesson has taken its colour.
  bool get isDone => ms >= 154;

  /// Whether the note of the next lesson has lit up.
  bool get isNextLit => _isLesson && ms >= 620;

  double get finishedScale => 1 + .38 * _hop(_between(ms, 100, 420));

  double get nextScale =>
      .8 + .2 * Curves.easeOutBack.transform(_between(ms, 620, 380));

  /// How strong the halo of the finished lesson is.
  double get halo =>
      _isLesson ? Curves.easeOutCubic.transform(_between(ms, 200, 400)) : 0;

  /// The circle that leaves the finished lesson, 0 to 1. Null when there is none.
  double? get ripple {
    final share = _between(ms, 140, 720);
    return share > 0 && share < 1 ? share : null;
  }

  /// How high the note of rank [index] is, 0 to 1.
  double lift(int index) =>
      _isLesson ? 0 : _hop(_between(ms, 420 + index * 85, 340));

  /// How much of the closing bar is drawn, 0 to 1.
  double get bar =>
      _isLesson ? 0 : Curves.easeOutCubic.transform(_between(ms, 900, 420));

  /// Seconds since the strings were plucked. Null when they are still.
  double? get plucked {
    final seconds = (ms - 120) / 1000;
    return seconds > 0 && ms < celebrationTime.inMilliseconds ? seconds : null;
  }
}

/// How far a string is from its place at [along] (0 to 1), [seconds] after it was
/// plucked at [at]: about 1 at first, then nothing. Both ends are held.
double stringOffset({
  required double along,
  required double at,
  required double seconds,
  required int string,
}) {
  var sum = 0.0;
  for (var h = 1; h <= 5; h++) {
    sum +=
        math.sin(h * math.pi * at) *
        math.sin(h * math.pi * along) *
        math.cos(2 * math.pi * (3.4 + string * .35) * h * seconds) /
        h;
  }
  return sum * math.exp(-3 * seconds);
}

/// What the ring of the day looks like [ms] after the goal was reached: it
/// closes, turns green, and the checks land with it.
///
/// Drawings: `Refonte-seance-faite-mouvement-*`.
class GoalMotion {
  const GoalMotion(this.ms);

  final double ms;

  /// How much of what was missing the ring has filled, 0 to 1.
  double get filled => Curves.easeOutCubic.transform(_between(ms, 150, 700));

  bool get isClosed => ms >= 850;

  double get ringScale => 1 + .3 * _hop(_between(ms, 850, 380));

  double get checkScale => Curves.easeOutBack.transform(_between(ms, 850, 420));

  /// The circle that leaves the ring, 0 to 1. Null when there is none.
  double? get ripple {
    final share = _between(ms, 850, 650);
    return share > 0 && share < 1 ? share : null;
  }
}
