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

import 'package:flutter/material.dart';

import '../notation/opening_notes.dart';
import 'opening_notes_layout.dart';
import 'smufl.dart';

/// Colours of [OpeningNotesPainter].
typedef OpeningNotesColors = ({
  Color staff,
  Color barline,

  /// Clef, key, metre, rests, accidentals.
  Color ink,

  /// Stems and beams.
  Color stem,
  Color rightHand,
  Color leftHand,
});

/// Draws the opening notes of a piece on one staff, or an empty staff closed by
/// a final bar line when they are not known.
///
/// Drawings: `Refonte-catalogue-*`, `Refonte-batterie-catalogue-*`,
/// `Refonte-catalogue-simple-*`.
class OpeningNotesPainter extends CustomPainter {
  const OpeningNotesPainter({
    required this.opening,
    required this.space,
    required this.colors,
    this.atMost,
  });

  final OpeningNotes opening;

  /// At most this many signs of a melody, see [layOutOpening].
  final int? atMost;

  /// Wished distance between two staff lines; smaller when the notes would leave
  /// the paper.
  final double space;
  final OpeningNotesColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final layout = layOutOpening(opening, size, space, atMost: atMost);
    _Engraver(canvas, size, opening, layout, colors).draw();
  }

  @override
  bool shouldRepaint(OpeningNotesPainter old) =>
      old.opening != opening ||
      old.space != space ||
      old.atMost != atMost ||
      old.colors != colors;
}

class _Engraver {
  _Engraver(this.canvas, this.size, this.opening, this.layout, this.colors);

  final Canvas canvas;
  final Size size;
  final OpeningNotes opening;
  final OpeningLayout layout;
  final OpeningNotesColors colors;

  double get s => layout.space;
  double y(double fromTopLine) => layout.top + fromTopLine * s;

  void draw() {
    for (var i = 0; i < 5; i++) {
      _line(
        Offset(layout.left, y(i.toDouble())),
        Offset(layout.right, y(i.toDouble())),
        colors.staff,
        1,
      );
    }
    _head();
    if (!opening.hasNotes) return _finalBarline();
    for (final x in layout.barlines) {
      _line(Offset(x, y(0)), Offset(x, y(4)), colors.barline, 1.2);
    }
    for (final voice in layout.voices) {
      for (final group in voice.groups) {
        _stems(group, voice);
      }
      for (final event in voice.events) {
        _event(event, voice);
      }
      voice.tuplets.forEach(_tuplet);
    }
  }

  /// Clef, key signature and metre.
  void _head() {
    final glyph = switch (opening.clef) {
      OpeningClef.treble => Smufl.gClef,
      OpeningClef.bass => Smufl.fClef,
      OpeningClef.alto => Smufl.cClef,
      OpeningClef.percussion => Smufl.percussionClef,
    };
    final line = opening.isDrums ? 3 : opening.clefLine;
    final clefX = layout.left + s * (opening.isDrums ? .4 : .2);
    Smufl.draw(canvas, glyph, clefX, y(5.0 - line), s, colors.ink);
    // Written for the treble clef, the signature moves with the clef.
    Smufl.drawKeySignature(
      canvas,
      layout.keyX,
      y(4) - opening.keyShift * s / 2,
      s,
      opening.keyFifths,
      false,
      colors.ink,
    );
    if (opening.beatType > 0) {
      Smufl.drawTimeSignature(
        canvas,
        layout.timeX,
        y(4),
        s,
        opening.beats,
        opening.beatType,
        colors.ink,
      );
    }
  }

  void _finalBarline() {
    final thin = layout.right - s * .7;
    _line(Offset(thin, y(0)), Offset(thin, y(4)), colors.barline, 1.2);
    canvas.drawRect(
      Rect.fromLTRB(layout.right - s * .35, y(0), layout.right, y(4)),
      Paint()..color = colors.barline,
    );
  }

  void _line(Offset a, Offset b, Color color, double width) => canvas.drawLine(
    a,
    b,
    Paint()
      ..color = color
      ..strokeWidth = width,
  );

  void _stems(PlacedGroup group, PlacedVoice voice) {
    final sign = group.up ? 1 : -1;
    final width = math.max(1.2, s * .13);
    double stemX(PlacedEvent e) => e.x + sign * s * .6;
    for (final e in group.events) {
      _line(
        Offset(stemX(e), y(group.up ? e.lowest : e.highest)),
        Offset(stemX(e), y(group.stemEnd)),
        colors.stem,
        width,
      );
    }
    if (group.events.length == 1) {
      _flag(group, stemX(group.events.single) - width / 2);
      return;
    }
    final paint = Paint()..color = colors.stem;
    final events = group.events;
    void beam(double from, double to, int level) {
      final edge = y(group.stemEnd) + sign * level * s * .75;
      canvas.drawRect(
        Rect.fromLTRB(
          from - width / 2,
          edge - (group.up ? 0 : s * .5),
          to + width / 2,
          edge + (group.up ? s * .5 : 0),
        ),
        paint,
      );
    }

    final levels = [for (final e in events) beamCount(e.event.value)];
    for (var level = 0; level < levels.reduce(math.max); level++) {
      var start = 0;
      while (start < events.length) {
        if (levels[start] <= level) {
          start++;
          continue;
        }
        var end = start;
        while (end + 1 < events.length && levels[end + 1] > level) {
          end++;
        }
        if (end > start) {
          beam(stemX(events[start]), stemX(events[end]), level);
        } else {
          // A shorter note alone under the beam: a stub towards its beat.
          final x = stemX(events[start]);
          final towards = start == 0 ? x + s * .9 : x - s * .9;
          beam(math.min(x, towards), math.max(x, towards), level);
        }
        start = end + 1;
      }
    }
  }

  void _flag(PlacedGroup group, double x) {
    final glyph = switch (group.events.single.event.value) {
      8 => group.up ? Smufl.flag8thUp : Smufl.flag8thDown,
      16 => group.up ? Smufl.flag16thUp : Smufl.flag16thDown,
      >= 32 => group.up ? Smufl.flag32ndUp : Smufl.flag32ndDown,
      _ => null,
    };
    if (glyph != null) {
      Smufl.draw(canvas, glyph, x, y(group.stemEnd), s, colors.stem);
    }
  }

  void _event(PlacedEvent placed, PlacedVoice voice) {
    final event = placed.event;
    if (event.isRest) return _rest(placed);
    for (final note in event.notes) {
      _note(note, placed);
    }
    if (event.notes.any((n) => n.head == OpeningHead.openCross)) {
      canvas.drawCircle(
        Offset(placed.x, y(openMarkY(voice, placed))),
        s * .36,
        Paint()
          ..color = colors.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.2, s * .11),
      );
    }
  }

  void _rest(PlacedEvent placed) {
    final event = placed.event;
    final (glyph, line) = switch (event.value) {
      _ when event.fillsBar => (Smufl.restWhole, 1.0),
      0 => ('\u{E4E2}', 2.0),
      1 => (Smufl.restWhole, 1.0),
      2 => (Smufl.restHalf, 2.0),
      4 => (Smufl.restQuarter, 2.0),
      8 => (Smufl.rest8th, 2.0),
      16 => (Smufl.rest16th, 2.0),
      32 => ('\u{E4E8}', 2.0),
      64 => ('\u{E4E9}', 2.0),
      _ => ('\u{E4EA}', 2.0),
    };
    Smufl.draw(canvas, glyph, placed.x, y(line), s, colors.ink, centerX: true);
    _dots(placed, 1.5, colors.ink);
  }

  void _note(OpeningNote note, PlacedEvent placed) {
    final at = layout.positionOf(note);
    final centre = Offset(placed.x, y(at));
    void ledger(double line) => _line(
      Offset(centre.dx - s * 1.05, y(line)),
      Offset(centre.dx + s * 1.05, y(line)),
      opening.isDrums ? colors.barline : colors.staff,
      1,
    );
    for (var line = 5.0; line <= at; line++) {
      ledger(line);
    }
    for (var line = -1.0; line >= at; line--) {
      ledger(line);
    }
    final sign = switch (note.accidental) {
      '#' => Smufl.accidentalSharp,
      '##' => Smufl.accidentalDoubleSharp,
      'b' => Smufl.accidentalFlat,
      'bb' => Smufl.accidentalDoubleFlat,
      'n' => Smufl.accidentalNatural,
      _ => '',
    };
    final signX = centre.dx - s * (note.accidental.length > 1 ? 2.2 : 1.75);
    Smufl.draw(canvas, sign, signX, centre.dy, s * .9, colors.ink);
    final color = note.degree <= placed.leftUpTo
        ? colors.leftHand
        : colors.rightHand;
    if (note.head != OpeningHead.oval) {
      Smufl.draw(
        canvas,
        Smufl.noteheadXBlack,
        centre.dx,
        centre.dy,
        s,
        color,
        centerX: true,
      );
    } else {
      _oval(centre, placed.event.value, color);
    }
    // A dot sits in a space, never on a line.
    _dots(placed, at == at.roundToDouble() ? at - .5 : at, color);
  }

  void _oval(Offset centre, int value, Color color) {
    if (value == 0) {
      Smufl.draw(
        canvas,
        '\u{E0A0}',
        centre.dx,
        centre.dy,
        s,
        color,
        centerX: true,
      );
      return;
    }
    final hollow = value <= 2;
    canvas
      ..save()
      ..translate(centre.dx, centre.dy)
      ..rotate(-20 * math.pi / 180)
      ..drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: s * (hollow ? 1.16 : 1.32),
          height: s * (hollow ? .72 : .96),
        ),
        Paint()
          ..color = color
          ..style = hollow ? PaintingStyle.stroke : PaintingStyle.fill
          ..strokeWidth = s * .24,
      )
      ..restore();
  }

  void _dots(PlacedEvent placed, double at, Color color) {
    for (var i = 0; i < placed.event.dots; i++) {
      canvas.drawCircle(
        Offset(placed.x + s * (1.25 + i * .55), y(at)),
        s * .2,
        Paint()..color = color,
      );
    }
  }

  void _tuplet(PlacedTuplet tuplet) {
    final glyph = Smufl.tupletNumber(tuplet.number);
    final middle = (tuplet.from + tuplet.to) / 2;
    final line = y(tuplet.y);
    Smufl.draw(
      canvas,
      glyph,
      middle,
      line + s * .5,
      s * .62,
      colors.ink,
      centerX: true,
    );
    if (tuplet.beamed) return;
    final hook = s * (tuplet.above ? .5 : -.5);
    for (final (outer, inner) in [
      (tuplet.from - s * .7, middle - s * .8),
      (tuplet.to + s * .7, middle + s * .8),
    ]) {
      _line(Offset(outer, line), Offset(outer, line + hook), colors.ink, 1);
      _line(Offset(outer, line), Offset(inner, line), colors.ink, 1);
    }
  }
}
