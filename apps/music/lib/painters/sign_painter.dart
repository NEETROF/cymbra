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

import '../notation/music_signs.dart';
import '../theme/cymbra_tokens.dart';
import 'ornament_sign.dart';
import 'smufl.dart';

const _stemColor = Color(0xFF4A4252);

/// Shared strokes of the signs: a staff of five lines, with the vertical
/// position counted in staff spaces from its top line.
class _Pen {
  _Pen(this.canvas, this.size, this.space, {double shift = 0})
    : middle = size.width / 2,
      _top = size.height / 2 + shift * space - 2 * space;

  final Canvas canvas;
  final Size size;
  final double space;
  final double middle;
  final double _top;

  double y(double line) => _top + line * space;

  void staff({double from = 0, double? to, Color? color}) {
    for (var line = 0; line < 5; line++) {
      this.line(
        Offset(from, y(line.toDouble())),
        Offset(to ?? size.width, y(line.toDouble())),
        color ?? CymbraTokens.staffLine,
        math.max(1, space * .09),
      );
    }
  }

  void line(Offset a, Offset b, Color color, double width) => canvas.drawLine(
    a,
    b,
    Paint()
      ..color = color
      ..strokeWidth = width,
  );

  void glyph(
    String glyph,
    double line,
    Color color, {
    double? x,
    double scale = 1,
    bool center = true,
  }) => Smufl.draw(
    canvas,
    glyph,
    x ?? middle,
    y(line),
    space * scale,
    color,
    centerX: center,
  );

  void note(double x, double line, Color color) =>
      glyph(Smufl.noteQuarterUp, line, color, x: x);

  /// A note head alone, tilted as in the drawings.
  void head(double x, double line, Color color) {
    canvas
      ..save()
      ..translate(x, y(line))
      ..rotate(-20 * math.pi / 180)
      ..drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: space * 1.32,
          height: space * .96,
        ),
        Paint()..color = color,
      )
      ..restore();
  }

  void stem(double x, double from, double to) => line(
    Offset(x, y(from)),
    Offset(x, y(to)),
    _stemColor,
    math.max(1.3, space * .12),
  );

  void beam(double from, double to, double line) => canvas.drawRect(
    Rect.fromLTRB(from - .7, y(line), to + .7, y(line) + space * .5),
    Paint()..color = _stemColor,
  );

  void dot(double x, double line, double radius, Color color) => canvas
      .drawCircle(Offset(x, y(line)), space * radius, Paint()..color = color);

  void ring(double x, double line, double radius, Color color, double width) =>
      canvas.drawCircle(
        Offset(x, y(line)),
        space * radius,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = width,
      );

  void bar(double x, Color color, {double width = .16}) => line(
    Offset(x, y(0)),
    Offset(x, y(4)),
    color,
    math.max(1.4, space * width),
  );

  void path(
    Path path,
    Color color,
    double width, {
    StrokeCap cap = StrokeCap.butt,
    StrokeJoin join = StrokeJoin.miter,
  }) => canvas.drawPath(
    path,
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = cap
      ..strokeJoin = join,
  );

  void arc(double from, double to, double line, double depth, Color color) =>
      path(
        Path()
          ..moveTo(from, y(line))
          ..quadraticBezierTo(
            (from + to) / 2,
            y(line) + depth * space,
            to,
            y(line),
          ),
        color,
        math.max(1.8, space * .2),
        cap: StrokeCap.round,
      );

  /// Words written on a score ("D.C.", "8va", "1."), on their baseline.
  void words(
    String text,
    double x,
    double line,
    double sizeInSpaces,
    Color color, {
    bool center = true,
    bool italic = true,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'Georgia',
          fontFamilyFallback: const ['Noto Serif', 'Times New Roman', 'serif'],
          fontSize: space * sizeInSpaces,
          fontWeight: FontWeight.w700,
          fontStyle: italic ? FontStyle.italic : FontStyle.normal,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final baseline = painter.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    painter
      ..paint(
        canvas,
        Offset(center ? x - painter.width / 2 : x, y(line) - baseline),
      )
      ..dispose();
  }
}

/// One sign on its staff, as in the cards of the sign list, or [enlarged] in
/// the detail, where the sign itself takes the accent.
///
/// [tokens] are those of the paper (`CymbraTokens.onPaper`).
class SignPainter extends CustomPainter {
  const SignPainter({
    required this.sign,
    required this.space,
    required this.tokens,
    this.enlarged = false,
    this.percussion = false,
  });

  final MusicSign sign;

  /// Distance between two staff lines.
  final double space;
  final CymbraTokens tokens;
  final bool enlarged;

  /// The drums count four beats a measure in the drawings, the piano three.
  final bool percussion;

  /// How far the staff is moved from the middle, in staff spaces, so that the
  /// sign sits in the middle of its card.
  double get _shift => switch (sign) {
    MusicSign.kick => -.8,
    _ when sign.kitPiece != null => 1.57,
    MusicSign.whole ||
    MusicSign.half ||
    MusicSign.quarter ||
    MusicSign.eighth ||
    MusicSign.dotted ||
    MusicSign.beamed ||
    MusicSign.triplet ||
    MusicSign.grace ||
    MusicSign.sharp ||
    MusicSign.flat ||
    MusicSign.natural ||
    MusicSign.keySignature ||
    MusicSign.restWhole ||
    MusicSign.restHalf ||
    MusicSign.restQuarter ||
    MusicSign.restEighth => .36,
    _ => .25,
  };

  bool get _onStaff => switch (sign) {
    MusicSign.brace ||
    MusicSign.segno ||
    MusicSign.coda ||
    MusicSign.daCapo ||
    MusicSign.dalSegno ||
    MusicSign.fine ||
    MusicSign.pianissimo ||
    MusicSign.piano ||
    MusicSign.mezzoPiano ||
    MusicSign.mezzoForte ||
    MusicSign.forte ||
    MusicSign.fortissimo ||
    MusicSign.sforzando ||
    MusicSign.crescendo ||
    MusicSign.decrescendo => false,
    _ => true,
  };

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    final pen = _Pen(canvas, size, space, shift: _shift);
    if (_onStaff) pen.staff();
    _draw(pen);
    canvas.restore();
  }

  void _draw(_Pen p) {
    final c = p.middle;
    final s = space;
    final ink = tokens.text;
    final color = enlarged ? tokens.accent : ink;
    final hand = enlarged ? tokens.accent : tokens.rightHand;

    void altered(String glyph) => p
      ..glyph(glyph, 2.5, color, x: c - s * 1.1)
      ..note(c + s * .9, 2.5, ink);
    void stroke(double line, double top) => p
      ..head(c, line, hand)
      ..stem(c + s * .6, line, top);
    void cross(double line, double top) => p
      ..glyph(Smufl.noteheadXBlack, line, hand)
      ..stem(c + s * .55, line, top);
    void hairpin(double open, double closed) => p.path(
      Path()
        ..moveTo(c + open * s, p.y(1))
        ..lineTo(c + closed * s, p.y(2))
        ..lineTo(c + open * s, p.y(3)),
      color,
      s * .2,
      join: StrokeJoin.round,
    );
    void ending(String number, {required bool closed}) {
      final bracket = Path()
        ..moveTo(c - s * 2.8, p.y(-.35))
        ..lineTo(c - s * 2.8, p.y(-1.8))
        ..lineTo(c + s * 2.8, p.y(-1.8));
      if (closed) bracket.lineTo(c + s * 2.8, p.y(-.35));
      p
        ..path(bracket, color, math.max(1.5, s * .15))
        ..words(
          number,
          c - s * 2.4,
          -.45,
          1.25,
          color,
          center: false,
          italic: false,
        );
    }

    switch (sign) {
      case MusicSign.whole:
        p.glyph(Smufl.noteheadWhole, 2.5, color);
      case MusicSign.half:
        p.glyph(Smufl.noteHalfUp, 2.5, color);
      case MusicSign.quarter:
        p.note(c, 2.5, color);
      case MusicSign.eighth:
        p.glyph(Smufl.note8thUp, 2.5, color);
      case MusicSign.dotted:
        p
          ..note(c, 2.5, color)
          ..dot(c + s * 1.3, 2.5, .22, color);
      case MusicSign.beamed:
        for (final x in [c - s * 1.3, c + s * 1.3]) {
          p
            ..head(x, 2.5, color)
            ..stem(x + s * .6, 2.5, -.9);
        }
        p.beam(c - s * .7, c + s * 1.9, -.9);
      case MusicSign.triplet:
        for (final x in [c - s * 2.1, c, c + s * 2.1]) {
          p
            ..head(x, 2.5, color)
            ..stem(x + s * .6, 2.5, -.6);
        }
        p
          ..beam(c - s * 1.5, c + s * 2.7, -.6)
          ..glyph(Smufl.tupletNumber(3), -1.1, color, x: c + s * .6, scale: .8);
      case MusicSign.grace:
        p
          ..glyph(Smufl.graceNoteStemUp, 2.5, color, x: c - s * 1.3, scale: .72)
          ..note(c + s * .9, 2.5, ink);
      case MusicSign.trill ||
          MusicSign.mordent ||
          MusicSign.lowerMordent ||
          MusicSign.turn:
        p
          ..head(c, 1.5, ink)
          ..stem(c - s * .6, 1.5, 4.9)
          ..glyph(ornamentGlyph(sign.ornament!.kind), -.7, color);
      case MusicSign.sharp:
        altered(Smufl.accidentalSharp);
      case MusicSign.flat:
        altered(Smufl.accidentalFlat);
      case MusicSign.natural:
        altered(Smufl.accidentalNatural);
      case MusicSign.keySignature:
        p
          ..glyph(Smufl.gClef, 3, ink, x: c - s * 1.9)
          ..glyph(Smufl.accidentalSharp, 0, color, x: c + s * .7)
          ..glyph(Smufl.accidentalSharp, 1.5, color, x: c + s * 1.8);
      case MusicSign.restWhole:
        p.glyph(Smufl.restWhole, 1, color);
      case MusicSign.restHalf:
        p.glyph(Smufl.restHalf, 2, color);
      case MusicSign.restQuarter:
        p.glyph(Smufl.restQuarter, 2, color);
      case MusicSign.restEighth:
        p.glyph(Smufl.rest8th, 2, color);
      case MusicSign.kick:
        p
          ..head(c, 3.5, enlarged ? tokens.accent : tokens.leftHand)
          ..stem(c - s * .6, 3.5, 6.4);
      case MusicSign.snare:
        stroke(1.5, -1.6);
      case MusicSign.tomHigh:
        stroke(.5, -2.4);
      case MusicSign.tomHiMid:
        stroke(1, -2);
      case MusicSign.tomLow:
        stroke(2, -1.1);
      case MusicSign.tomFloor:
        stroke(2.5, -.6);
      case MusicSign.hiHat:
        cross(-.5, -3);
      case MusicSign.hiHatOpen:
        cross(-.5, -3);
        p.ring(c, -2.3, .4, color, math.max(1.4, s * .14));
      case MusicSign.crash:
        p.line(
          Offset(c - s * 1.1, p.y(-1)),
          Offset(c + s * 1.1, p.y(-1)),
          const Color(0xFF8D8478),
          math.max(1.2, s * .1),
        );
        cross(-1, -3.4);
      case MusicSign.trebleClef:
        p.glyph(Smufl.gClef, 3, color);
      case MusicSign.bassClef:
        p.glyph(Smufl.fClef, 1, color);
      case MusicSign.cClef:
        p.glyph(Smufl.cClef, 2, color);
      case MusicSign.percussionClef:
        p.glyph(Smufl.percussionClef, 2, color);
      case MusicSign.timeSignature:
        p
          ..glyph(Smufl.timeSigDigit(percussion ? 4 : 3), 1, color)
          ..glyph(Smufl.timeSigDigit(4), 3, color);
      case MusicSign.barLine:
        p
          ..bar(c, color)
          ..note(c - s * 2.6, 2.5, ink)
          ..note(c + s * 2.2, 2.5, ink);
      case MusicSign.ledgerLine:
        p
          ..line(
            Offset(c - s * 1.2, p.y(5)),
            Offset(c + s * 1.2, p.y(5)),
            color,
            math.max(1.6, s * .16),
          )
          ..note(c, 5, ink);
      case MusicSign.tie:
        p
          ..note(c - s * 2, 2.5, ink)
          ..note(c + s * 2, 2.5, ink)
          ..arc(c - s * 2, c + s * 2, 3.4, 1.3, color);
      case MusicSign.slur:
        p
          ..note(c - s * 3, 3.5, ink)
          ..note(c, 2.5, ink)
          ..note(c + s * 3, 3, ink)
          ..arc(c - s * 3, c + s * 3, 4.5, 1.4, color);
      case MusicSign.brace:
        _brace(p, color, ink);
      case MusicSign.dot:
        p
          ..note(c - s * .3, 2.5, ink)
          ..dot(c + s * 1.2, 2.5, .3, color);
      case MusicSign.octave:
        p
          ..note(c - s * 1.2, 3.5, ink)
          ..note(c + s * 1.6, 3, ink)
          ..words('8va', c - s * 2.6, -.9, 1.5, color);
        final end = c + s * 2.8;
        final width = math.max(1.4, s * .12);
        for (var x = c - s * .9; x < end; x += s * .85) {
          p.line(
            Offset(x, p.y(-1.2)),
            Offset(math.min(x + s * .5, end), p.y(-1.2)),
            color,
            width,
          );
        }
        p.line(Offset(end, p.y(-1.2)), Offset(end, p.y(-.6)), color, width);
      case MusicSign.staccato:
        p
          ..note(c, 2.5, ink)
          ..dot(c, 3.7, .26, color);
      case MusicSign.repeatStart:
        p
          ..bar(c - s * .7, color, width: .5)
          ..bar(c - s * .05, color)
          ..dot(c + s * .7, 1.5, .24, color)
          ..dot(c + s * .7, 2.5, .24, color);
      case MusicSign.repeatEnd:
        p
          ..dot(c - s * .7, 1.5, .24, color)
          ..dot(c - s * .7, 2.5, .24, color)
          ..bar(c + s * .05, color)
          ..bar(c + s * .7, color, width: .5);
      case MusicSign.firstEnding:
        ending('1.', closed: true);
        p
          ..note(c - s, 2.5, ink)
          ..bar(c + s * 2.1, color)
          ..bar(c + s * 2.7, color, width: .4)
          ..dot(c + s * 1.55, 1.5, .2, color)
          ..dot(c + s * 1.55, 2.5, .2, color);
      case MusicSign.secondEnding:
        ending('2.', closed: false);
        p.note(c, 2.5, ink);
      case MusicSign.measureRepeat:
        p
          ..line(
            Offset(c - s * 1.1, p.y(3)),
            Offset(c + s * 1.1, p.y(1)),
            color,
            s * .5,
          )
          ..dot(c - s * .9, 1.4, .27, color)
          ..dot(c + s * .9, 2.6, .27, color);
      case MusicSign.segno:
        p.glyph(Smufl.segno, 3.4, color);
      case MusicSign.coda:
        p.glyph(Smufl.coda, 3.4, color);
      case MusicSign.daCapo:
        p.words('D.C.', c, 2.7, 2.6, color);
      case MusicSign.dalSegno:
        p.words('D.S.', c, 2.7, 2.6, color);
      case MusicSign.fine:
        p.words('Fine', c, 2.7, 2.6, color);
      case MusicSign.pianissimo:
        p.glyph('\u{E52B}', 2.6, color);
      case MusicSign.piano:
        p.glyph('\u{E520}', 2.6, color);
      case MusicSign.mezzoPiano:
        p.glyph('\u{E52C}', 2.6, color);
      case MusicSign.mezzoForte:
        p.glyph('\u{E52D}', 2.6, color);
      case MusicSign.forte:
        p.glyph('\u{E522}', 2.6, color);
      case MusicSign.fortissimo:
        p.glyph('\u{E52F}', 2.6, color);
      case MusicSign.sforzando:
        p.glyph('\u{E539}', 2.6, color);
      case MusicSign.crescendo:
        hairpin(3, -3);
      case MusicSign.decrescendo:
        hairpin(-3, 3);
      case MusicSign.accent:
        p
          ..note(c, 2.5, ink)
          ..path(
            Path()
              ..moveTo(c - s * .9, p.y(4.3))
              ..lineTo(c + s * .9, p.y(4.9))
              ..lineTo(c - s * .9, p.y(5.5)),
            color,
            s * .22,
          );
    }
  }

  /// Two small staves held by the brace.
  void _brace(_Pen p, Color color, Color ink) {
    final q = space * .52;
    final x = p.middle - space * 2.4;
    final top = p.size.height / 2 - q * 6;
    for (final staff in const [0, 8]) {
      for (var line = 0; line < 5; line++) {
        final y = top + (staff + line) * q;
        p.line(
          Offset(x, y),
          Offset(p.size.width, y),
          CymbraTokens.staffLine,
          1,
        );
      }
    }
    final s = space;
    p
      ..line(Offset(x, top), Offset(x, top + 12 * q), ink, 1.6)
      ..path(
        Path()
          ..moveTo(x - s * .4, top)
          ..relativeCubicTo(-s * 1.1, q * 2, s * .35, q * 4.6, -s * .75, q * 6)
          ..relativeCubicTo(s * 1.1, q * 1.4, -s * .35, q * 4, s * .75, q * 6),
        color,
        s * .34,
        cap: StrokeCap.round,
      );
  }

  @override
  bool shouldRepaint(SignPainter old) =>
      old.sign != sign ||
      old.space != space ||
      old.tokens != tokens ||
      old.enlarged != enlarged ||
      old.percussion != percussion;
}

/// Two notes side by side on their clef, the second one with the sign: a sharp,
/// a flat, a natural, or the ring of the open hi-hat.
class SignPairPainter extends CustomPainter {
  const SignPairPainter({
    required this.sign,
    required this.space,
    required this.margin,
    required this.tokens,
    this.captions,
    this.captionStyle = const TextStyle(),
  });

  final MusicSign sign;
  final double space;
  final double margin;
  final CymbraTokens tokens;

  /// Under the two strokes of the hi-hat.
  final (String, String)? captions;
  final TextStyle captionStyle;

  static bool draws(MusicSign sign) =>
      sign.isAccidental || sign == MusicSign.hiHatOpen;

  @override
  void paint(Canvas canvas, Size size) {
    final s = space;
    final ink = tokens.text;
    final accent = tokens.accent;
    final drums = sign == MusicSign.hiHatOpen;
    final p = _Pen(canvas, size, s, shift: drums ? .7 : 0)
      ..staff(from: margin, to: size.width - margin);
    if (drums) {
      p.glyph(Smufl.percussionClef, 2, ink, x: margin + s * .4, center: false);
      for (final (at, open) in const [(.38, false), (.66, true)]) {
        final x = size.width * at + s * .55;
        p
          ..glyph(
            Smufl.noteheadXBlack,
            -.5,
            open ? accent : tokens.rightHand,
            x: x,
          )
          ..stem(x + s * .55, -.5, -3);
        if (open) p.ring(x, -2.1, .42, accent, s * .16);
        if (captions case (final closed, final opened)) {
          _caption(p, open ? opened : closed, x, open ? accent : null);
        }
      }
      return;
    }
    p.glyph(Smufl.gClef, 3, ink, x: margin + s * .3, center: false);
    // The plain note comes first, except for the natural, which cancels.
    final first = size.width * .46;
    final second = size.width * .76;
    final (before, line, after) = switch (sign) {
      MusicSign.flat => (null, 3.0, Smufl.accidentalFlat),
      MusicSign.natural => (
        Smufl.accidentalSharp,
        3.5,
        Smufl.accidentalNatural,
      ),
      _ => (null, 3.5, Smufl.accidentalSharp),
    };
    if (before != null) p.glyph(before, line, ink, x: first - s * 1.5);
    p
      ..note(first, line, ink)
      ..glyph(after, line, accent, x: second - s * 1.5)
      ..note(second, line, ink);
  }

  void _caption(_Pen p, String text, double x, Color? color) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: captionStyle.copyWith(color: color ?? tokens.mutedText),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final box = Rect.fromCenter(
      center: Offset(x, p.y(1)),
      width: painter.width,
      height: painter.height,
    );
    // The staff stops around the words.
    p.canvas.drawRect(
      Rect.fromCenter(
        center: box.center,
        width: box.width + 6,
        height: box.height * .8,
      ),
      Paint()..color = tokens.paper,
    );
    painter
      ..paint(p.canvas, box.topLeft)
      ..dispose();
  }

  @override
  bool shouldRepaint(SignPairPainter old) =>
      old.sign != sign ||
      old.space != space ||
      old.margin != margin ||
      old.tokens != tokens ||
      old.captions != captions ||
      old.captionStyle != captionStyle;
}

/// The few signs over "Lire la musique" in the help.
class SignSamplePainter extends CustomPainter {
  const SignSamplePainter({
    required this.space,
    required this.margin,
    required this.tokens,
  });

  final double space;
  final double margin;
  final CymbraTokens tokens;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final blue = tokens.rightHand;
    final p = _Pen(canvas, size, space);
    for (var line = 0; line < 5; line++) {
      p.line(
        Offset(margin, p.y(line.toDouble())),
        Offset(w - margin, p.y(line.toDouble())),
        const Color(0xFFC9BDA8),
        1.4,
      );
    }
    p
      ..glyph(
        Smufl.gClef,
        3,
        tokens.text,
        x: margin + space * .3,
        center: false,
      )
      ..glyph(Smufl.restQuarter, 2, tokens.text, x: w * .4)
      ..glyph(Smufl.accidentalSharp, 2.5, tokens.accent, x: w * .58)
      ..note(w * .66, 2.5, blue)
      ..glyph(Smufl.note8thUp, 2.5, blue, x: w * .86);
  }

  @override
  bool shouldRepaint(SignSamplePainter old) =>
      old.space != space || old.margin != margin || old.tokens != tokens;
}

/// Seven white keys from C to B, with the key a sharp, a flat or a natural
/// asks for in the accent of the right hand.
class SignKeyboardPainter extends CustomPainter {
  const SignKeyboardPainter({
    required this.sign,
    required this.names,
    required this.nameStyle,
    required this.compact,
    required this.lit,
    required this.whiteKey,
    required this.blackKey,
  });

  /// [MusicSign.sharp], [MusicSign.flat] or [MusicSign.natural].
  final MusicSign sign;

  /// The names of F and G.
  final (String, String) names;
  final TextStyle nameStyle;
  final bool compact;
  final Color lit;
  final Color whiteKey;
  final Color blackKey;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / 7;
    final radius = Radius.circular(compact ? 6 : 9);
    final onWhite = sign == MusicSign.natural;
    canvas
      ..save()
      ..clipRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          Radius.circular(compact ? 10 : 14),
        ),
      )
      ..drawRect(Offset.zero & size, Paint()..color = blackKey);
    for (var i = 0; i < 7; i++) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(i * unit + 1, -8, (i + 1) * unit - 1, size.height - 1),
          radius,
        ),
        Paint()..color = onWhite && i == 3 ? lit : whiteKey,
      );
    }
    for (final (i, name) in [(3, names.$1), (4, names.$2)]) {
      final painter = TextPainter(
        text: TextSpan(
          text: name,
          style: nameStyle.copyWith(
            color: onWhite && i == 3 ? whiteKey : blackKey,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter
        ..paint(
          canvas,
          Offset(
            (i + .5) * unit - painter.width / 2,
            size.height - (compact ? 6 : 10) - painter.height,
          ),
        )
        ..dispose();
    }
    for (final i in const [0, 1, 3, 4, 5]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(
            (i + .7) * unit,
            -8,
            (i + 1.3) * unit,
            size.height * .6,
          ),
          Radius.circular(compact ? 4 : 6),
        ),
        Paint()..color = !onWhite && i == 3 ? lit : blackKey,
      );
    }
    if (!onWhite) {
      Smufl.draw(
        canvas,
        sign == MusicSign.flat ? Smufl.accidentalFlat : Smufl.accidentalSharp,
        4 * unit,
        size.height * .6 - (compact ? 8 : 14),
        compact ? 5 : 7.5,
        const Color(0xFFFFFFFF),
        centerX: true,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(SignKeyboardPainter old) =>
      old.sign != sign ||
      old.names != names ||
      old.nameStyle != nameStyle ||
      old.compact != compact ||
      old.lit != lit;
}
