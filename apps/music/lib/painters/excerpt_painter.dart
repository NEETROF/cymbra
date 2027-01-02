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

import '../src/rust/api/musicxml.dart' show HeadClass;
import '../state/player_data.dart';
import '../state/run_review.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'beam_groups.dart';
import 'partition_spacing.dart'
    show drawRestDots, restExtent, restGlyphOf, restStand;
import 'smufl.dart';

/// Bar lines and stems on paper, between the staff lines and the ink.
const Color _barLine = Color(0xFF8D8478);
const Color _stem = Color(0xFF4A4252);

/// The sign over a note to redo: a cross for a missed one, an arrow to the
/// right for a late one and to the left for an early one.
void paintMistakeMark(
  Canvas canvas,
  Offset centre,
  double radius,
  MistakeKind kind, {
  required Color error,
  required Color paper,
}) {
  final fill = Paint()..color = error;
  final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  if (kind != MistakeKind.early && kind != MistakeKind.late) {
    canvas.drawCircle(centre, radius, fill);
    final arm = radius * .38;
    line
      ..color = const Color(0xFFFFFFFF)
      ..strokeWidth = radius * .24;
    canvas
      ..drawLine(centre + Offset(-arm, -arm), centre + Offset(arm, arm), line)
      ..drawLine(centre + Offset(-arm, arm), centre + Offset(arm, -arm), line);
    return;
  }
  canvas
    ..drawCircle(centre, radius - .8, Paint()..color = paper)
    ..drawCircle(
      centre,
      radius - .8,
      line
        ..color = error
        ..strokeWidth = 1.6,
    );
  final side = kind == MistakeKind.late ? 1.0 : -1.0;
  Offset at(double x, double y) =>
      centre + Offset(side * x * radius, y * radius);
  canvas.drawPath(
    Path()
      ..moveTo(at(-.45, 0).dx, at(-.45, 0).dy)
      ..lineTo(at(.45, 0).dx, at(.45, 0).dy)
      ..moveTo(at(.09, -.36).dx, at(.09, -.36).dy)
      ..lineTo(at(.45, 0).dx, at(.45, 0).dy)
      ..lineTo(at(.09, .36).dx, at(.09, .36).dy),
    line..strokeWidth = radius * .2,
  );
}

/// One or two measures of the score on paper, engraved to fill their space,
/// with the notes to redo in red.
///
/// Drawings: `Refonte-bilan-*`, `Refonte-revoir-*`, `Refonte-batterie-bilan-*`,
/// `Refonte-batterie-revoir-*`.
class ExcerptPainter extends CustomPainter {
  ExcerptPainter({
    required this.score,
    required this.slots,
    required this.tokens,
    this.marks = const {},
    this.ringed = const {},
    this.columnMs,
    this.ringWidth = 3.4,
    this.opening = false,
    this.handStems = false,
  });

  final ReplayScore score;

  /// The played measures to draw, in a row.
  final List<int> slots;

  /// Ink colours, those of the paper.
  final CymbraTokens tokens;

  /// What went wrong with a note, by its rank in the score.
  final Map<int, MistakeKind> marks;

  /// Notes the review is about.
  final Set<int> ringed;

  /// Tints the column at that instant.
  final double? columnMs;
  final double ringWidth;

  /// The first measures, as the sheet starts: with the time signature and
  /// without the numbers of the measures.
  final bool opening;

  /// Whether a stem takes the colour of its note, as in the score being played.
  final bool handStems;

  bool get _kit => score.isPercussion;

  static int _bottomStep(String sign, int line) {
    if (sign == 'percussion') return 30; // E4, as in treble
    final reference = switch (sign) {
      'F' => 24, // F3
      'C' => 28, // C4
      _ => 32, // G4
    };
    return reference - (line - 1) * 2;
  }

  /// Staff step of [note], 0 on the bottom line, 8 on the top one.
  static int _stepOf(TimedNote note) {
    const white = [0, 0, 1, 1, 2, 3, 3, 4, 4, 5, 5, 6];
    final written =
        note.diatonic ??
        (note.clefSign == 'percussion'
            ? 34
            : (note.pitch ~/ 12 - 1) * 7 + white[note.pitch % 12]);
    return written - _bottomStep(note.clefSign, note.clefLine);
  }

  static int _flagsOf(TimedNote note) =>
      beamCountOf(note.noteType, quarters: note.quarters ?? 1);

  static bool _hasStem(TimedNote note) =>
      note.noteType != 'whole' && (note.quarters ?? 1) < 3.5;

  static String _headOf(TimedNote note) {
    final cross =
        note.headClass == HeadClass.x || note.headClass == HeadClass.xOpen;
    final quarters = note.quarters ?? 1;
    final whole = note.noteType == 'whole' || quarters >= 3.5;
    final half =
        note.noteType == 'half' || (note.noteType == null && quarters >= 1.5);
    if (whole) return cross ? Smufl.noteheadXWhole : Smufl.noteheadWhole;
    if (half) return cross ? Smufl.noteheadXHalf : Smufl.noteheadHalf;
    return cross ? Smufl.noteheadXBlack : Smufl.noteheadBlack;
  }

  bool _shown(num ms) => slots.contains(score.slotOf(ms));

  @override
  void paint(Canvas canvas, Size size) {
    final chords = <_Chord>[];
    final byKey = <(int, int, int, bool), _Chord>{};
    void add(TimedNote note, int index) {
      if (!_shown(note.startMs)) return;
      final key = (note.startMs, note.staff, note.voice, note.isGrace);
      final chord = byKey.putIfAbsent(key, () {
        final fresh = _Chord(note);
        chords.add(fresh);
        return fresh;
      });
      // The principal note carries the beams.
      if (!note.isChord && chord.lead.isChord) chord.lead = note;
      chord.heads.add(_Head(note, index, _stepOf(note)));
    }

    for (var i = 0; i < score.notes.length; i++) {
      add(score.notes[i], i);
    }
    for (final note in score.tieContinuations) {
      add(note, -1);
    }
    chords.sort((a, b) => a.lead.startMs.compareTo(b.lead.startMs));
    final layout = _Layout.of(this, size, chords);
    _paintColumn(canvas, size, layout);
    _paintStaves(canvas, size, layout);
    _paintRests(canvas, layout);
    _paintChords(canvas, layout, chords);
    _paintTies(canvas, layout, chords);
    // Red notes are enough on the first measures.
    if (!opening) _paintMarks(canvas, layout, chords);
  }

  void _paintColumn(Canvas canvas, Size size, _Layout g) {
    final ms = columnMs;
    if (ms == null || !_shown(ms)) return;
    final x = g.xAt(ms);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(
          x - g.sp * 1.2,
          g.sp * .6,
          x + g.sp * 1.2,
          size.height - g.sp * .6,
        ),
        Radius.circular(g.sp * .5),
      ),
      Paint()..color = tokens.accent.withValues(alpha: .14),
    );
  }

  void _paintStaves(Canvas canvas, Size size, _Layout g) {
    final sp = g.sp;
    final line = Paint()
      ..color = CymbraTokens.staffLine
      ..strokeWidth = math.max(1, sp * .06);
    final bar = Paint()
      ..color = _barLine
      ..strokeWidth = 1.4;
    final left = sp * .8;
    final right = size.width - sp * .8;
    final key = score.keyAt(slots.first);
    for (final staff in g.staves) {
      final top = g.topOf(staff);
      for (var i = 0; i < 5; i++) {
        canvas.drawLine(
          Offset(left, top + i * sp),
          Offset(right, top + i * sp),
          line,
        );
      }
      final (sign, clefLine) = _clefOf(staff);
      Smufl.draw(
        canvas,
        Smufl.clef(sign),
        sp * 1.3,
        sign == 'percussion' ? top + 2 * sp : top + (5 - clefLine) * sp,
        sp,
        tokens.text,
      );
      if (!_kit && key != 0) {
        Smufl.drawKeySignature(
          canvas,
          sp * 4.6,
          top + 4 * sp,
          sp,
          key,
          sign == 'F',
          tokens.text,
        );
      }
    }
    if (_kit || opening) {
      final slot = slots.first;
      final (beats, beatType) = slot < score.measureTimes.length
          ? (score.measureTimes[slot].beats, score.measureTimes[slot].beatType)
          : (score.beats, score.beatType);
      for (final staff in g.staves) {
        Smufl.drawTimeSignature(
          canvas,
          _kit ? sp * 3.6 : sp * (4.9 + (key == 0 ? 0 : .95 * key.abs() + .3)),
          g.topOf(staff) + 4 * sp,
          sp,
          beats,
          beatType,
          tokens.text,
        );
      }
    }
    final from = g.topOf(g.staves.first);
    final to = g.topOf(g.staves.last) + 4 * sp;
    if (g.staves.length > 1) {
      canvas.drawLine(Offset(left, from), Offset(left, to), bar);
    }
    for (var i = 1; i <= slots.length; i++) {
      final x = i == slots.length ? right : g.barX(i);
      canvas.drawLine(Offset(x, from), Offset(x, to), bar);
    }
    for (var i = 0; i < (opening ? 0 : slots.length); i++) {
      final number = TextPainter(
        text: TextSpan(
          text: '${score.measureOfSlot(slots[i]) + 1}',
          style: TextStyle(
            fontFamily: kTextFamily,
            fontSize: _kit ? 15 : math.max(12, sp * 1.05),
            fontWeight: FontWeight.w700,
            fontVariations: const [FontVariation.weight(700)],
            color: tokens.mutedText,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      number.paint(
        canvas,
        Offset(
          math.max(g.barX(i) - number.width * .4, sp * .8),
          from + g.markAbove * sp - number.height / 2,
        ),
      );
    }
  }

  (String, int) _clefOf(int staff) {
    TimedNote? before;
    for (final note in score.notes) {
      if (note.staff != staff) continue;
      before ??= note;
      if (score.slotOf(note.startMs) > slots.first) break;
      before = note;
      if (score.slotOf(note.startMs) == slots.first) break;
    }
    if (before != null) return (before.clefSign, before.clefLine);
    if (_kit) return ('percussion', 2);
    return staff >= 2 ? ('F', 4) : ('G', 2);
  }

  /// The shown rests with their sign and its line, in staff spaces from the top
  /// one. Two voices on a staff rest on either side of its middle.
  List<_PlacedRest> _placedRests() {
    final voices = <(int, int), Set<int>>{};
    void voice(int ms, int staff, int voice) =>
        voices.putIfAbsent((score.slotOf(ms), staff), () => {}).add(voice);
    for (final note in score.notes) {
      voice(note.startMs, note.staff, note.voice);
    }
    for (final rest in score.rests) {
      voice(rest.startMs, rest.staff, rest.voice);
    }
    return [
      for (final rest in score.rests)
        if (_shown(rest.startMs))
          () {
            final sign = restGlyphOf(
              rest.noteType,
              quarters: rest.quarters ?? 1,
              fillsMeasure: rest.fillsMeasure,
            );
            final shared =
                voices[(score.slotOf(rest.startMs), rest.staff)]!.length > 1;
            final shift = !shared ? 0.0 : (rest.voice == 1 ? -2.0 : 2.0);
            final line = 2 + restStand(sign) + shift;
            return (rest: rest, sign: sign, line: line);
          }(),
    ];
  }

  void _paintRests(Canvas canvas, _Layout g) {
    for (final (:rest, :sign, :line) in _placedRests()) {
      if (!g.staves.contains(rest.staff)) continue;
      final i = slots.indexOf(score.slotOf(rest.startMs));
      final at = Offset(
        // One that fills its measure is in the middle of it.
        rest.fillsMeasure
            ? (g.barX(i) + g.barX(i + 1)) / 2
            : g.xAt(rest.startMs.toDouble()),
        g.topOf(rest.staff) + line * g.sp,
      );
      Smufl.draw(canvas, sign, at.dx, at.dy, g.sp, tokens.text, centerX: true);
      drawRestDots(canvas, sign, at, g.sp, rest.dots, tokens.text);
    }
  }

  bool _stemUp(Iterable<_Chord> chords) {
    final lead = chords.first.lead;
    if (_kit) return lead.stemUp ?? lead.voice == 1;
    if (chords.length == 1 && lead.stemUp != null) return lead.stemUp!;
    final written = [for (final c in chords) ?c.lead.stemUp];
    if (written.isNotEmpty) {
      return written.where((up) => up).length * 2 >= written.length;
    }
    var far = 0;
    for (final head in chords.expand((c) => c.heads)) {
      final from = head.step - 4;
      if (from.abs() > far.abs()) far = from;
    }
    return far < 0;
  }

  void _paintChords(Canvas canvas, _Layout g, List<_Chord> chords) {
    final beamed = <_Chord>{};
    final groups = beamGroupsOf(
      chords,
      member: (c) => (
        beams: c.lead.beams,
        staff: c.lead.staff,
        voice: c.lead.voice,
        onset: c.lead.startMs,
        isGrace: c.lead.isGrace,
        isChord: false,
      ),
    );
    for (final group in groups) {
      if (group.length < 2) continue;
      beamed.addAll(group);
      _paintBeam(canvas, g, group);
    }
    for (final chord in chords) {
      final up = _stemUp([chord]);
      if (!beamed.contains(chord) && _hasStem(chord.lead)) {
        final sp = g.sp * chord.scale;
        final x = _stemX(g, chord, up);
        final ys = [for (final h in chord.heads) g.yOf(chord, h)];
        final from = up ? ys.reduce(math.max) : ys.reduce(math.min);
        final tip =
            (up ? ys.reduce(math.min) : ys.reduce(math.max)) +
            (up ? -3.3 : 3.3) * sp;
        final color = _stemColor(chord);
        _line(canvas, Offset(x, from), Offset(x, tip), sp, color);
        if (Smufl.flag(_flagsOf(chord.lead), up: up) case final flag?) {
          Smufl.draw(canvas, flag, x, tip, sp, color);
        }
      }
      _paintHeads(canvas, g, chord, up);
    }
  }

  Color _stemColor(_Chord chord) => !handStems
      ? _stem
      : chord.heads.any((h) => marks[h.index]?.counts ?? false)
      ? tokens.error
      : _handColor(chord.lead);

  void _line(Canvas canvas, Offset from, Offset to, double sp, Color color) =>
      canvas.drawLine(
        from,
        to,
        Paint()
          ..color = color
          ..strokeWidth = math.max(1.2, sp * .09),
      );

  double _stemX(_Layout g, _Chord chord, bool up) =>
      g.xOf(chord) + (up ? .56 : -.56) * g.sp * chord.scale;

  void _paintBeam(Canvas canvas, _Layout g, List<_Chord> group) {
    final sp = g.sp * group.first.scale;
    final crossing = {for (final c in group) c.lead.staff}.length > 1;
    final ups = [
      if (crossing)
        for (final c in group) c.lead.staff >= 2
      else
        for (final _ in group) _stemUp(group),
    ];
    final ys = [
      for (final (i, c) in group.indexed)
        [
          for (final h in c.heads) g.yOf(c, h),
        ].reduce(ups[i] ? math.min : math.max),
    ];
    final up = ups.first;
    final y =
        (crossing
            ? kneeBeamY([for (final v in ys) Offset(0, v)], ups, sp)
            : null) ??
        (up ? ys.reduce(math.min) - 3 * sp : ys.reduce(math.max) + 3 * sp);
    final xs = [for (final (i, c) in group.indexed) _stemX(g, c, ups[i])];
    final step = (up ? .75 : -.75) * sp;
    for (final (i, c) in group.indexed) {
      final far = [
        for (final h in c.heads) g.yOf(c, h),
      ].reduce(ups[i] ? math.max : math.min);
      // The beams stack on the first stem's side: one coming from the other
      // side runs on to reach them.
      final last = ups[i] == up ? 0 : math.max(0, _flagsOf(c.lead) - 1);
      _line(
        canvas,
        Offset(xs[i], far),
        Offset(xs[i], y + last * step),
        sp,
        _stemColor(c),
      );
    }
    final beam = Paint()..color = _stemColor(group.first);
    void bar(double from, double to, double at) => canvas.drawRect(
      Rect.fromLTRB(from - .7, at - sp * .25, to + .7, at + sp * .25),
      beam,
    );
    for (final span in beamSpansOf([for (final c in group) _flagsOf(c.lead)])) {
      final (from, to) = beamEdges(span, xs, sp);
      bar(from, to, y + span.level * step);
    }
  }

  void _paintHeads(Canvas canvas, _Layout g, _Chord chord, bool up) {
    final sp = g.sp * chord.scale;
    final x = g.xOf(chord);
    final heads = [...chord.heads]..sort((a, b) => a.step.compareTo(b.step));
    final ledger = Paint()
      ..color = CymbraTokens.staffLine
      ..strokeWidth = math.max(1.2, sp * .08);
    final top = g.topOf(chord.lead.staff);
    var accidentals = 0;
    var aside = false;
    for (final (i, head) in heads.indexed) {
      final y = g.yOf(chord, head);
      // Two neighbours cannot share a side of the stem.
      aside = i > 0 && head.step - heads[i - 1].step == 1 && !aside;
      final hx = x + (aside ? 1.12 * sp : 0);
      for (var s = -2; s >= head.step; s -= 2) {
        final ly = top + (8 - s) * g.sp / 2;
        canvas.drawLine(
          Offset(hx - sp * 1.05, ly),
          Offset(hx + sp * 1.05, ly),
          ledger,
        );
      }
      for (var s = 10; s <= head.step; s += 2) {
        final ly = top + (8 - s) * g.sp / 2;
        canvas.drawLine(
          Offset(hx - sp * 1.05, ly),
          Offset(hx + sp * 1.05, ly),
          ledger,
        );
      }
      final kind = marks[head.index];
      final color = kind != null && kind.counts
          ? tokens.error
          : _handColor(head.note);
      Smufl.draw(canvas, _headOf(head.note), hx, y, sp, color, centerX: true);
      final sign = switch (head.note.accidental) {
        final token? => Smufl.accidental(token),
        null => null,
      };
      if (sign != null) {
        Smufl.draw(
          canvas,
          sign,
          x - sp * (1.25 + accidentals % 2),
          y,
          sp,
          color,
          centerX: true,
        );
        accidentals++;
      }
      for (var d = 0; d < head.note.dots; d++) {
        final lift = head.step.isEven ? -g.sp / 2 : 0.0;
        canvas.drawCircle(
          Offset(hx + sp * (1.05 + d * .5), y + lift),
          sp * .2,
          Paint()..color = color,
        );
      }
      if (head.note.headClass == HeadClass.xOpen) {
        // An open hi-hat: a circle over the beam, under the signs.
        canvas.drawCircle(
          Offset(hx, top + (g.markAbove + 2.05) * g.sp),
          g.sp * .36,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.4, g.sp * .12)
            ..color = tokens.text,
        );
      }
      if (ringed.contains(head.index)) {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(hx, y),
            width: g.sp * 2.3,
            height: g.sp * 2,
          ),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = ringWidth
            ..color = tokens.accent,
        );
      }
    }
  }

  Color _handColor(TimedNote note) {
    final left = _kit ? note.voice != 1 : note.staff >= 2;
    return left ? tokens.leftHand : tokens.rightHand;
  }

  void _paintTies(Canvas canvas, _Layout g, List<_Chord> chords) {
    final paint = Paint()
      ..color = _stem
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.2, g.sp * .12);
    for (final chord in chords) {
      for (final head in chord.heads) {
        final from = head.note.tieFromMs;
        if (from == null) continue;
        final y = g.yOf(chord, head);
        final end = g.xOf(chord) - g.sp * .5;
        // Tied to a measure that is not drawn: the arc comes from the left.
        final start = _shown(from)
            ? g.xAt(from.toDouble()) + g.sp * .5
            : end - g.sp * 1.8;
        final bow = (_stemUp([chord]) ? 1 : -1) * g.sp;
        canvas.drawPath(
          Path()
            ..moveTo(start, y + bow * .7)
            ..quadraticBezierTo(
              (start + end) / 2,
              y + bow * 1.6,
              end,
              y + bow * .7,
            ),
          paint,
        );
      }
    }
  }

  void _paintMarks(Canvas canvas, _Layout g, List<_Chord> chords) {
    final stacked = <(int, bool), int>{};
    for (final chord in chords) {
      MistakeKind? shown;
      for (final head in chord.heads) {
        final kind = marks[head.index];
        if (kind == null || !kind.counts) continue;
        if (shown == null || kind.index < shown.index) shown = kind;
      }
      if (shown == null) continue;
      final below = _kit ? chord.lead.voice != 1 : chord.lead.staff >= 2;
      final rank = stacked.update(
        (chord.lead.startMs, below),
        (n) => n + 1,
        ifAbsent: () => 0,
      );
      final radius = _kit ? g.sp * .78 : math.max(8.0, g.sp * .82);
      final base = below
          ? g.topOf(g.staves.last) + g.markBelow * g.sp
          : g.topOf(g.staves.first) + g.markAbove * g.sp;
      paintMistakeMark(
        canvas,
        Offset(g.xOf(chord), base + (below ? 1 : -1) * rank * (radius * 2 + 2)),
        radius,
        shown,
        error: tokens.error,
        paper: tokens.paper,
      );
    }
  }

  @override
  bool shouldRepaint(ExcerptPainter old) =>
      old.score != score ||
      !_same(old.slots, slots) ||
      old.tokens != tokens ||
      old.marks != marks ||
      old.ringed != ringed ||
      old.columnMs != columnMs ||
      old.ringWidth != ringWidth ||
      old.opening != opening ||
      old.handStems != handStems;

  static bool _same(List<int> a, List<int> b) =>
      a.length == b.length && a.indexed.every((e) => b[e.$1] == e.$2);
}

class _Head {
  _Head(this.note, this.index, this.step);
  final TimedNote note;
  final int index;
  final int step;
}

typedef _PlacedRest = ({TimedRest rest, String sign, double line});

/// The notes sharing one stem.
class _Chord {
  _Chord(this.lead);
  TimedNote lead;
  final List<_Head> heads = [];

  double get scale => lead.isGrace ? .62 : 1;
}

/// Where everything goes, in the largest staff that fits.
class _Layout {
  _Layout._({
    required this.painter,
    required this.width,
    required this.sp,
    required this.staves,
    required this.tops,
    required this.header,
    required this.markAbove,
    required this.markBelow,
  });

  factory _Layout.of(ExcerptPainter painter, Size size, List<_Chord> chords) {
    final score = painter.score;
    final kit = score.isPercussion;
    final staves = {for (final n in score.notes) n.staff}.toList()..sort();
    if (staves.isEmpty) staves.add(1);
    final rests = painter._placedRests();
    (double, double) reach(int staff) => _reachOf(staff, chords, rests);
    final (highest, _) = reach(staves.first);
    final (_, lowest) = reach(staves.last);
    final markAbove = kit
        ? -math.max(7.0, highest + 6.4)
        : -math.max(2.5, highest + 1.6);
    final markBelow = 4.0 + math.max<double>(kit ? 4.3 : 3.1, lowest + 1.6);
    final over = kit ? 3.2 : (markAbove < -2.5 ? 1.4 : 2.1);
    var units = -markAbove + over;
    final tops = <double>[units];
    for (var i = 1; i < staves.length; i++) {
      final (_, below) = reach(staves[i - 1]);
      final (above, _) = reach(staves[i]);
      units += 4 + math.max(5.6, below + above + 1.6);
      tops.add(units);
    }
    units += markBelow + 1.1;

    final key = kit ? 0 : score.keyAt(painter.slots.first).abs();
    final header =
        (key == 0 ? 5.6 : 4.6 + .95 * key + 1.9) +
        (painter.opening && !kit ? 1.6 : 0);
    // Close notes need a smaller staff, so that their heads do not touch.
    final closest = _closest(painter, chords);
    final tallest = size.height / units;
    // width / count - header * sp / count - 2.4 sp, times closest, is 1.45 sp.
    final count = painter.slots.length;
    final widest =
        size.width *
        closest /
        count /
        (1.45 + closest * (2.4 + (header + .8) / count));
    var sp = math.min(tallest, math.max(widest, tallest * .3));
    // A start with few notes keeps air around them.
    if (painter.opening) sp = math.min(sp, size.height * .0615);
    final free = (size.height - units * sp) / 2;
    return _Layout._(
      painter: painter,
      width: size.width,
      sp: sp,
      staves: staves,
      tops: [for (final t in tops) free + t * sp],
      header: header * sp,
      markAbove: markAbove,
      markBelow: markBelow,
    );
  }

  /// How far the notes and rests reach over and under their staff, in staff
  /// spaces.
  static (double, double) _reachOf(
    int staff,
    List<_Chord> chords,
    List<_PlacedRest> rests,
  ) {
    var above = 0.0, below = 0.0;
    for (final chord in chords.where((c) => c.lead.staff == staff)) {
      for (final head in chord.heads) {
        above = math.max(above, (head.step - 8) / 2);
        below = math.max(below, -head.step / 2);
      }
    }
    for (final (:rest, :sign, :line) in rests) {
      if (rest.staff != staff) continue;
      final ink = restExtent(sign);
      above = math.max(above, ink.top - line);
      below = math.max(below, line + ink.bottom - 4);
    }
    return (above, below);
  }

  /// The shortest time between two notes, as a share of their measure.
  static double _closest(ExcerptPainter painter, List<_Chord> chords) {
    final score = painter.score;
    var closest = 1.0;
    for (final slot in painter.slots) {
      final length = score.slotEnd(slot) - score.slotStart(slot);
      if (length <= 0) continue;
      final onsets = {
        for (final c in chords)
          if (!c.lead.isGrace && score.slotOf(c.lead.startMs) == slot)
            c.lead.startMs,
      }.toList()..sort();
      for (var i = 1; i < onsets.length; i++) {
        closest = math.min(closest, (onsets[i] - onsets[i - 1]) / length);
      }
    }
    return closest;
  }

  final ExcerptPainter painter;
  final double width;

  /// Distance between two staff lines.
  final double sp;
  final List<int> staves;
  final List<double> tops;
  final double header;

  /// Centre of the marks and of the measure numbers, in staff spaces from the
  /// top line of the nearest staff.
  final double markAbove;
  final double markBelow;

  double topOf(int staff) {
    final i = staves.indexOf(staff);
    return tops[i < 0 ? 0 : i];
  }

  double get _measure => (width - header - sp * .8) / painter.slots.length;

  /// Left edge of the drawn measure [i]; the right edge of the last one for
  /// their number.
  double barX(int i) => header + i * _measure;

  double xAt(double ms) {
    final score = painter.score;
    final slot = score.slotOf(ms);
    final i = math.max(0, painter.slots.indexOf(slot));
    final length = score.slotEnd(slot) - score.slotStart(slot);
    final t = length <= 0 ? 0.0 : (ms - score.slotStart(slot)) / length;
    return barX(i) +
        sp * 1.9 +
        t.clamp(0, 1).toDouble() * (_measure - sp * 2.4);
  }

  double xOf(_Chord chord) =>
      xAt(chord.lead.startMs.toDouble()) - (chord.lead.isGrace ? sp * .7 : 0);

  double yOf(_Chord chord, _Head head) =>
      topOf(chord.lead.staff) + (8 - head.step) * sp / 2;
}
