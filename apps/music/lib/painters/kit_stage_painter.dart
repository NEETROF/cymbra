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

import 'package:flutter/rendering.dart';

import '../theme/cymbra_tokens.dart';

/// The pieces of the kit one can hit on the Sounds screen, with the General
/// MIDI number each one sounds.
enum StagePiece {
  hiHat(42, Size(190, 90)),
  crash(49, Size(230, 90)),
  kick(36, Size(270, 150)),
  snare(38, Size(206, 130));

  const StagePiece(this.gm, this._touch);

  final int gm;

  /// The area to touch, at the full size of the drawing.
  final Size _touch;
}

/// Where the pieces stand in a stage of [size]. [scale] is the size of the kit
/// and [hit] the height of the line one hits, per format.
class KitStageLayout {
  const KitStageLayout({
    required this.size,
    required this.scale,
    required this.hit,
  });

  final Size size;
  final double scale;
  final double hit;

  Offset centreOf(StagePiece piece) => switch (piece) {
    StagePiece.hiHat => Offset(
      math.max(size.width * .14, 92 * scale + 16),
      hit + 52 * scale,
    ),
    StagePiece.crash => Offset(
      math.min(size.width * .85, size.width - 112 * scale - 16),
      hit + 46 * scale,
    ),
    StagePiece.snare => Offset(size.width * .36, hit + 98 * scale),
    StagePiece.kick => Offset(size.width * .6, size.height + 22 * scale),
  };

  /// The piece at [position]. The snare stands in front of the others.
  StagePiece? pieceAt(Offset position) {
    for (final piece in const [
      StagePiece.snare,
      StagePiece.kick,
      StagePiece.hiHat,
      StagePiece.crash,
    ]) {
      if (touchOf(piece).contains(position)) return piece;
    }
    return null;
  }

  /// What one touches to play [piece], never thinner than a finger.
  Rect touchOf(StagePiece piece) {
    final centre = centreOf(piece);
    final width = piece._touch.width * scale;
    final height = math.max(44.0, piece._touch.height * scale);
    final y = switch (piece) {
      StagePiece.snare => hit + 125 * scale,
      StagePiece.kick => size.height - 60 * scale,
      _ => centre.dy,
    };
    return Rect.fromLTWH(
      centre.dx - width / 2,
      (y - height / 2).clamp(0, math.max(0, size.height - height)).toDouble(),
      width,
      height,
    );
  }
}

/// Four pieces of a kit on a dark stage: lacquered shells, ivory heads, brass.
///
/// Drawings: `Refonte-batterie-sons-*` (`heroKit` and `kit2` of
/// `design/music/generator/new.mjs`). The stage is dark in both themes.
class KitStagePainter extends CustomPainter {
  const KitStagePainter({
    required this.layout,
    required this.names,
    required this.nameStyle,
    this.sounding = const {},
  });

  static const background = Color(0xFF1A151F);

  /// Words over the stage, or over the dark body of a keyboard.
  static const hintColor = Color(0xFFF5F0E6);
  static const _lacquer = Color(0xFF7A2333);
  static const _nameColor = Color(0xFFD9D2E0);
  static const _stage = CymbraTokens.dark;

  final KitStageLayout layout;
  final Map<StagePiece, String> names;
  final TextStyle nameStyle;
  final Set<StagePiece> sounding;

  double get _q => layout.scale;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..drawRect(Offset.zero & size, Paint()..color = background);
    _kick(canvas);
    _cymbal(canvas, size, StagePiece.crash, 112, 24);
    _cymbal(canvas, size, StagePiece.hiHat, 92, 21);
    _snare(canvas);
    canvas.restore();
  }

  void _oval(Canvas canvas, Offset centre, double rx, double ry, Color color) =>
      canvas.drawOval(
        Rect.fromCenter(center: centre, width: rx * 2, height: ry * 2),
        Paint()..color = color,
      );

  void _glow(Canvas canvas, Offset centre, double rx, double ry, Color color) =>
      canvas.drawOval(
        Rect.fromCenter(
          center: centre,
          width: rx * 2 * 1.12,
          height: ry * 2 * 1.5,
        ),
        Paint()
          ..color = color.withValues(alpha: .55)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 16 * _q),
      );

  void _name(
    Canvas canvas,
    StagePiece piece,
    double baseline, {
    required Color color,
    bool outlined = false,
    bool strong = false,
  }) {
    TextPainter painter(TextStyle style) => TextPainter(
      text: TextSpan(text: names[piece], style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final style = strong
        ? nameStyle.copyWith(
            fontWeight: FontWeight.w700,
            fontVariations: const [FontVariation.weight(700)],
          )
        : nameStyle;
    void draw(TextStyle style) {
      final text = painter(style);
      final ascent = text.computeDistanceToActualBaseline(
        TextBaseline.alphabetic,
      );
      text
        ..paint(
          canvas,
          Offset(layout.centreOf(piece).dx - text.width / 2, baseline - ascent),
        )
        ..dispose();
    }

    if (outlined) {
      draw(
        style.copyWith(
          foreground: Paint()
            ..color = background
            ..style = PaintingStyle.stroke
            ..strokeWidth = 8,
        ),
      );
    }
    draw(style.copyWith(color: color));
  }

  double get _fontSize => nameStyle.fontSize!;

  void _kick(Canvas canvas) {
    final centre = layout.centreOf(StagePiece.kick);
    final lit = sounding.contains(StagePiece.kick);
    final r = 165 * _q;
    if (lit) _glow(canvas, centre, r, r * .75, _stage.leftHand);
    _oval(canvas, centre, r, r, _lacquer);
    _oval(canvas, centre, r - 7 * _q, r - 7 * _q, const Color(0xFF4F1521));
    _oval(
      canvas,
      centre,
      r - 12 * _q,
      r - 12 * _q,
      lit ? const Color(0xFFFFD9A3) : _stage.paper,
    );
    _oval(
      canvas,
      centre - Offset(0, 46 * _q),
      20 * _q,
      20 * _q,
      const Color(0xFFE3D8C2),
    );
    _name(
      canvas,
      StagePiece.kick,
      centre.dy - 84 * _q,
      color: _stage.onPaper.text,
    );
  }

  void _cymbal(
    Canvas canvas,
    Size size,
    StagePiece piece,
    double width,
    double height,
  ) {
    final centre = layout.centreOf(piece);
    final lit = sounding.contains(piece);
    final rx = width * _q;
    final ry = height * _q;
    canvas.drawLine(
      centre,
      Offset(centre.dx, size.height),
      Paint()
        ..color = _stage.line
        ..strokeWidth = 4 * _q,
    );
    if (lit) _glow(canvas, centre, rx, ry, _stage.rightHand);
    _oval(
      canvas,
      centre + Offset(0, 2.5 * _q),
      rx,
      ry,
      const Color(0xFF8A7647),
    );
    _oval(
      canvas,
      centre,
      rx,
      ry,
      lit ? const Color(0xFFCFE0FF) : const Color(0xFFDCCB9F),
    );
    final groove = Paint()
      ..color = lit ? const Color(0xFF6E93CE) : const Color(0xFFA8925E)
      ..style = PaintingStyle.stroke;
    for (final k in const [.8, .6, .42]) {
      canvas.drawOval(
        Rect.fromCenter(center: centre, width: rx * 2 * k, height: ry * 2 * k),
        groove,
      );
    }
    _oval(
      canvas,
      centre - Offset(0, 2 * _q),
      rx * .18,
      ry * .3,
      lit ? _stage.rightHand : const Color(0xFFB79F66),
    );
    _name(
      canvas,
      piece,
      centre.dy + ry + _fontSize * 1.55,
      color: _nameColor,
      outlined: true,
    );
  }

  void _snare(Canvas canvas) {
    final centre = layout.centreOf(StagePiece.snare);
    final lit = sounding.contains(StagePiece.snare);
    final rx = 102 * _q;
    final ry = 27 * _q;
    final depth = 66 * _q;
    final hoop = 7 * _q;
    final radius = Radius.elliptical(rx, ry);
    if (lit) _glow(canvas, centre, rx, ry * 1.3, _stage.rightHand);
    canvas
      ..drawPath(
        Path()
          ..moveTo(centre.dx - rx, centre.dy)
          ..relativeLineTo(0, depth)
          ..relativeArcToPoint(
            Offset(2 * rx, 0),
            radius: radius,
            clockwise: false,
          )
          ..relativeLineTo(0, -depth)
          ..close(),
        Paint()..color = _lacquer,
      )
      ..drawPath(
        Path()
          ..moveTo(centre.dx - rx, centre.dy + depth - hoop)
          ..relativeLineTo(0, hoop)
          ..relativeArcToPoint(
            Offset(2 * rx, 0),
            radius: radius,
            clockwise: false,
          )
          ..relativeLineTo(0, -hoop)
          ..relativeArcToPoint(Offset(-2 * rx, 0), radius: radius)
          ..close(),
        Paint()..color = const Color(0xFFCFC7B8),
      );
    _oval(canvas, centre + Offset(0, 4 * _q), rx, ry, const Color(0xFFA79F92));
    _oval(canvas, centre, rx, ry, const Color(0xFFE6DECF));
    _oval(
      canvas,
      centre,
      rx - 7 * _q,
      ry - 3 * _q,
      lit ? const Color(0xFFA9CBFF) : _stage.paper,
    );
    _name(
      canvas,
      StagePiece.snare,
      centre.dy + ry + depth * .5 + _fontSize * .1,
      color: const Color(0xFFFFFFFF),
      strong: lit,
    );
  }

  @override
  bool shouldRepaint(KitStagePainter old) =>
      old.layout.size != layout.size ||
      old.layout.scale != layout.scale ||
      old.layout.hit != layout.hit ||
      old.names != names ||
      old.nameStyle != nameStyle ||
      old.sounding.length != sounding.length ||
      !old.sounding.containsAll(sounding);
}
