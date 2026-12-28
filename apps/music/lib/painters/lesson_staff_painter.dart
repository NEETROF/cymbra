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

import 'package:flutter/foundation.dart' show listEquals, mapEquals;
import 'package:flutter/material.dart';

import '../courses/course_manifest.dart' show LessonStaffElement, LessonTimeSig;
import '../courses/lesson_pitch.dart';
import '../courses/lesson_rhythm.dart';
import '../state/note_label.dart' show NoteFigure;
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'smufl.dart';

/// Sizes of a lesson staff in a given box, shared by the drawing and by the
/// touch: [space] is the distance between two lines, [bottom] the height of the
/// lowest one, [first] the start of the notes and [step] the width of each.
@immutable
class LessonStaffGeometry {
  const LessonStaffGeometry._({
    required this.space,
    required this.bottom,
    required this.first,
    required this.step,
  });

  /// The largest staff, up to [maxSpace], that holds everything in [size].
  factory LessonStaffGeometry.fit({
    required Size size,
    required double maxSpace,
    required LessonClef clef,
    required int slots,
    int keyFifths = 0,
    bool time = false,
    bool names = false,
    bool barline = false,
    Iterable<LessonPitch> pitches = const [],
    bool tappable = false,
  }) {
    // In spaces from the lowest line: how far the drawing goes up and down.
    var up = clef == LessonClef.treble ? 5.6 : 4.4;
    var down = names ? 4.2 : (clef == LessonClef.treble ? 1.8 : .6);
    if (tappable) {
      // Room to touch one ledger line on each side.
      up = math.max(up, 5.6);
      down = math.max(down, 2);
    }
    for (final pitch in pitches) {
      final head = pitch.staffStep(clef) / 2;
      up = math.max(up, head + (head < 2 ? 3.7 : .8));
      down = math.max(down, (head < 2 ? .8 : 3.7) - head);
      if (names) down = math.max(down, 1.4 + 1.6 - head);
    }
    final signature = 5 + keyFifths.abs() * .95 + (time ? 2.4 : 0);
    final across = signature + slots * 2.6 + 1.5;
    final space = [
      maxSpace,
      size.height / (up + down),
      size.width / across,
    ].reduce(math.min);
    final first = signature * space;
    return LessonStaffGeometry._(
      space: space,
      // The staff sits in the middle, unless that would cut a note.
      bottom: (size.height / 2 + 2 * space).clamp(
        up * space,
        math.max(up * space, size.height - down * space),
      ),
      first: first,
      step: slots == 0
          ? 0
          : (size.width - first - space * (barline ? .4 : 1.5)) / slots,
    );
  }

  final double space;
  final double bottom;
  final double first;
  final double step;

  double centreOf(double slot) => first + step * (slot + .5);

  /// The line or space nearest to [dy], from the lowest line, up to three
  /// ledger lines out on each side.
  int stepAt(double dy) =>
      ((bottom - dy) / (space / 2)).round().clamp(-6, 14).toInt();

  /// Height of the names under the staff, clear of the lowest note.
  double namesTop(Iterable<LessonPitch> pitches, LessonClef clef) {
    var lowest = 0.0;
    for (final pitch in pitches) {
      final head = pitch.staffStep(clef) / 2;
      lowest = math.min(lowest, head < 2 ? head - .6 : head - 3.5);
    }
    return bottom + math.max(2.5, 1 - lowest) * space;
  }
}

/// A word under the staff, centred on a slot.
typedef StaffName = ({double slot, String text, Color? color});

/// The staff of a lesson, on paper.
///
/// An exercise needs one note in another colour, a note about to be placed and
/// names under the staff, which the painters of a score do not offer.
///
/// Drawings: `Refonte-lecon-portee-*`, `Refonte-lecon-jouer-*`,
/// `Refonte-lecon-placer-*`.
class LessonStaffPainter extends CustomPainter {
  const LessonStaffPainter({
    required this.tokens,
    required this.geometry,
    required this.clef,
    this.keyFifths = 0,
    this.time,
    this.elements = const [],
    this.slots = const [],
    this.colors = const {},
    this.names = const [],
    this.stacked = false,
    this.barline = false,
    this.ghost,
    this.ghostSlot = 0,
  });

  /// Ink colours, see [CymbraTokens.onPaper].
  final CymbraTokens tokens;
  final LessonStaffGeometry geometry;
  final LessonClef clef;
  final int keyFifths;
  final LessonTimeSig? time;
  final List<LessonStaffElement> elements;

  /// Slot of each element; its own rank when not said.
  final List<double> slots;

  /// Colour of an element that is not in the colour of its hand.
  final Map<int, Color> colors;
  final List<StaffName> names;

  /// Every note on the first slot: a chord.
  final bool stacked;
  final bool barline;

  /// A note put in the wrong place, about to go.
  final LessonPitch? ghost;
  final double ghostSlot;

  Color get _hand =>
      clef == LessonClef.treble ? tokens.rightHand : tokens.leftHand;

  double _slotOf(int index) =>
      stacked ? 0 : (index < slots.length ? slots[index] : index.toDouble());

  @override
  void paint(Canvas canvas, Size size) {
    final s = geometry.space;
    final bottom = geometry.bottom;
    final line = Paint()
      ..color = CymbraTokens.staffLine
      ..strokeWidth = math.max(1.2, s * .07);
    for (var i = 0; i < 5; i++) {
      final y = bottom - i * s;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
    if (barline) {
      canvas.drawLine(
        Offset(size.width - 1, bottom - 4 * s),
        Offset(size.width - 1, bottom),
        Paint()
          ..color = tokens.mutedText
          ..strokeWidth = 2,
      );
    }
    final treble = clef == LessonClef.treble;
    Smufl.draw(
      canvas,
      treble ? Smufl.gClef : Smufl.fClef,
      s * .4,
      bottom - (treble ? 1 : 3) * s,
      s,
      tokens.text,
    );
    var x = s * 3.7;
    x += Smufl.drawKeySignature(
      canvas,
      x,
      bottom,
      s,
      keyFifths,
      !treble,
      tokens.text,
    );
    if (time case final time?) {
      Smufl.drawTimeSignature(
        canvas,
        x,
        bottom,
        s,
        time.beats,
        time.beatType,
        tokens.text,
      );
    }
    final signs = lessonAccidentals([
      for (final element in elements) element.fig.rest ? null : element.pitch,
    ], keyFifths);
    for (var i = 0; i < elements.length; i++) {
      final element = elements[i];
      final centre = geometry.centreOf(_slotOf(i));
      if (element.pitch case final pitch? when !element.fig.rest) {
        _paintNote(
          canvas,
          pitch,
          element.fig,
          centre,
          colors[i] ?? _hand,
          sign: signs[i],
        );
      } else {
        _paintRest(canvas, element.fig, centre, colors[i] ?? tokens.mutedText);
      }
    }
    if (ghost case final ghost?) {
      _paintNote(
        canvas,
        ghost,
        const RhythmFigure(NoteFigure.quarter),
        geometry.centreOf(ghostSlot),
        tokens.error,
        sign: lessonAccidentals([ghost], keyFifths).single,
      );
    }
    _paintNames(canvas);
  }

  void _paintNames(Canvas canvas) {
    if (names.isEmpty) return;
    final s = geometry.space;
    final top = geometry.namesTop([
      for (final element in elements) ?element.pitch,
    ], clef);
    for (final name in names) {
      final text = TextPainter(
        text: TextSpan(
          text: name.text,
          style: CymbraType(tokens)
              .text(
                TextSize.s16,
                weight: FontWeight.w700,
                color: name.color ?? tokens.mutedText,
                height: 1,
              )
              .copyWith(
                fontSize: (s * .85).clamp(12, 28),
                fontFamilyFallback: const [Smufl.fontFamily],
              ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(
        canvas,
        Offset(geometry.centreOf(name.slot) - text.width / 2, top),
      );
      text.dispose();
    }
  }

  void _paintRest(Canvas canvas, RhythmFigure figure, double x, Color color) {
    final s = geometry.space;
    final bottom = geometry.bottom;
    // The whole rest hangs from the fourth line; the others are centred.
    final (glyph, y) = switch (figure.figure) {
      NoteFigure.whole => (Smufl.restWhole, bottom - 3 * s),
      NoteFigure.half => (Smufl.restHalf, bottom - 2 * s),
      NoteFigure.eighth => (Smufl.rest8th, bottom - 2 * s),
      NoteFigure.sixteenth => (Smufl.rest16th, bottom - 2 * s),
      _ => (Smufl.restQuarter, bottom - 2 * s),
    };
    Smufl.draw(canvas, glyph, x, y, s, color, centerX: true);
    _paintDots(canvas, figure.dots, x + s, bottom - 2.5 * s, color);
  }

  void _paintNote(
    Canvas canvas,
    LessonPitch pitch,
    RhythmFigure figure,
    double x,
    Color color, {
    required int? sign,
  }) {
    final s = geometry.space;
    final bottom = geometry.bottom;
    final step = pitch.staffStep(clef);
    final y = bottom - step * (s / 2);
    final left = x - Smufl.noteheadWidth * s / 2;

    final ledger = Paint()
      ..color = tokens.mutedText
      ..strokeWidth = math.max(1.4, s * .09);
    void ledgerAt(int line) {
      final ly = bottom - line * (s / 2);
      canvas.drawLine(
        Offset(x - s * 1.15, ly),
        Offset(x + s * 1.15, ly),
        ledger,
      );
    }

    for (var l = -2; l >= step; l -= 2) {
      ledgerAt(l);
    }
    for (var l = 10; l <= step; l += 2) {
      ledgerAt(l);
    }

    if (sign != null) {
      final glyph = switch (sign) {
        -2 => Smufl.accidentalDoubleFlat,
        -1 => Smufl.accidentalFlat,
        0 => Smufl.accidentalNatural,
        2 => Smufl.accidentalDoubleSharp,
        _ => Smufl.accidentalSharp,
      };
      Smufl.draw(canvas, glyph, left - 1.3 * s, y, s, color);
    }

    final head = switch (figure.figure) {
      NoteFigure.whole => Smufl.noteheadWhole,
      NoteFigure.half => Smufl.noteheadHalf,
      _ => Smufl.noteheadBlack,
    };
    Smufl.draw(canvas, head, left, y, s, color);
    _paintDots(
      canvas,
      figure.dots,
      left + Smufl.noteheadWidth * s,
      // Beside a note on a line, the dot goes in the space above.
      step.isEven ? y - s / 2 : y,
      color,
    );
    if (figure.figure == NoteFigure.whole) return;

    final up = step < 4;
    final stemX = left + (up ? Smufl.stemUpAnchorX : Smufl.stemDownAnchorX) * s;
    final base = y - (up ? Smufl.stemUpAnchorY : Smufl.stemDownAnchorY) * s;
    final tip = base + (up ? -3.2 : 3.2) * s;
    canvas.drawLine(
      Offset(stemX, base),
      Offset(stemX, tip),
      Paint()
        ..color = color
        ..strokeWidth = Smufl.stemThickness * s
        ..strokeCap = StrokeCap.round,
    );
    final flag = switch (figure.figure) {
      NoteFigure.eighth => up ? Smufl.flag8thUp : Smufl.flag8thDown,
      NoteFigure.sixteenth => up ? Smufl.flag16thUp : Smufl.flag16thDown,
      _ => null,
    };
    if (flag != null) Smufl.draw(canvas, flag, stemX, tip, s, color);
  }

  void _paintDots(Canvas canvas, int dots, double x, double y, Color color) {
    final s = geometry.space;
    for (var d = 0; d < dots; d++) {
      Smufl.draw(
        canvas,
        Smufl.augmentationDot,
        x + (.35 + d * .6) * s,
        y,
        s,
        color,
      );
    }
  }

  @override
  bool shouldRepaint(LessonStaffPainter old) =>
      old.tokens != tokens ||
      old.geometry.space != geometry.space ||
      old.geometry.bottom != geometry.bottom ||
      old.geometry.step != geometry.step ||
      old.clef != clef ||
      old.keyFifths != keyFifths ||
      old.time != time ||
      !listEquals(old.elements, elements) ||
      !listEquals(old.slots, slots) ||
      !mapEquals(old.colors, colors) ||
      !listEquals(old.names, names) ||
      old.stacked != stacked ||
      old.barline != barline ||
      old.ghost != ghost ||
      old.ghostSlot != ghostSlot;
}
