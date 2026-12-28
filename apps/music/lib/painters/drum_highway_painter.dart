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

import 'drum_kit_art.dart';
import 'drum_surface_painter.dart';

/// The drum stage: the same strokes as the cascade, coming toward the kit on a
/// road seen in perspective.
///
/// Drawings: `Refonte-batterie-scene-*`.
class DrumHighwayPainter extends DrumSurfacePainter {
  const DrumHighwayPainter(super.data);

  /// The time from the hit line to the end of the road.
  static const double roadMs = 4400;

  /// How fast things shrink with distance (true 1/z projection).
  static const double _depth = 2.38;

  @override
  double lookAheadMs(Size size) => roadMs;

  /// Size of a thing due in [inMs], 1 at the hit line. A stroke gone past keeps
  /// growing a little: stopping on the line would read as still to be played.
  static double scaleAt(double inMs) =>
      1 / (1 + _depth * (inMs / roadMs).clamp(-0.1, 1.0));

  double _yAt(double scale, Size size) {
    final compact = isCompact(size);
    final hit = hitLineY(size) - (compact ? 6 : 12);
    final horizon = compact ? 28.0 : 62.0;
    final far = scaleAt(roadMs);
    return horizon + (hit - horizon) * (scale - far) / (1 - far);
  }

  static double _xAt(double x, double scale, double middle) =>
      middle + (x - middle) * scale;

  double _laneWidth(DrumKitArt art) =>
      art.isLarge ? art.laneWidth : art.laneWidth * 0.915;

  (double, double, double) _road(DrumKitArt art) {
    final (from, to) = art.span;
    return (from, to, (from + to) / 2);
  }

  @override
  void paintBackdrop(Canvas canvas, Size size, DrumKitArt art) {
    canvas.drawRect(
      Rect.fromLTRB(0, 0, size.width, hitLineY(size)),
      Paint()..color = palette.background,
    );
    final (from, to, middle) = _road(art);
    final far = scaleAt(roadMs);
    final (top, bottom) = (_yAt(far, size), _yAt(1, size));
    Path strip(double left, double right) => Path()
      ..moveTo(_xAt(left, 1, middle), bottom)
      ..lineTo(_xAt(left, far, middle), top)
      ..lineTo(_xAt(right, far, middle), top)
      ..lineTo(_xAt(right, 1, middle), bottom)
      ..close();
    canvas.drawPath(
      strip(from, to),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: palette.road,
        ).createShader(Rect.fromLTRB(from, top, to, bottom)),
    );
    final half = _laneWidth(art) / 2;
    final band = Paint()..color = palette.ground.withValues(alpha: 0.45);
    for (var i = 0; i < data.lanes.length; i++) {
      final x = art.centreXOf(i);
      canvas.drawPath(strip(x - half, x + half), band);
    }
  }

  static double _fadeAt(double inMs) =>
      math.max(0.25, math.min(1, 1 - (inMs / roadMs - 0.7) * 2.6));

  @override
  void paintRule(
    Canvas canvas,
    Size size,
    DrumKitArt art,
    double inMs, {
    int? measure,
  }) {
    final compact = isCompact(size);
    final (from, to, middle) = _road(art);
    final scale = scaleAt(inMs);
    final y = _yAt(scale, size);
    final left = _xAt(from, scale, middle);
    canvas.drawLine(
      Offset(left, y),
      Offset(_xAt(to, scale, middle), y),
      Paint()
        ..color = measure == null ? palette.edge : palette.mutedText
        ..strokeWidth = measure == null ? 1 : (compact ? 1.4 : 2.2),
    );
    // Too far, the names would run into each other.
    if (measure != null && inMs < roadMs * 0.7) {
      paintMeasure(canvas, size, measure, Offset(left - (compact ? 6 : 12), y));
    }
  }

  @override
  void paintKick(
    Canvas canvas,
    Size size,
    DrumKitArt art,
    double inMs,
    double light,
  ) {
    final compact = isCompact(size);
    final (from, to, middle) = _road(art);
    final scale = scaleAt(inMs);
    final bottom = _yAt(scale, size);
    final height = (compact ? 5 : 11) * scale;
    final side = (compact ? 2.4 : 5) * scale;
    final face = Rect.fromLTRB(
      _xAt(from, scale, middle),
      bottom - height - side,
      _xAt(to, scale, middle),
      bottom - side,
    );
    final radius = Radius.circular(height * 0.45);
    final fade = _fadeAt(inMs);
    if (light > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(face.inflate(2), radius),
        Paint()
          ..color = palette.kick.withValues(alpha: 0.8 * light)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, compact ? 7 : 13),
      );
    }
    canvas
      ..drawRRect(
        RRect.fromLTRBR(face.left, face.top, face.right, bottom, radius),
        Paint()..color = palette.kickShade.withValues(alpha: fade),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(face, radius),
        Paint()..color = palette.kick.withValues(alpha: fade),
      );
  }

  @override
  void paintStroke(
    Canvas canvas,
    Size size,
    DrumKitArt art,
    int lane,
    DrumStroke stroke,
  ) {
    final compact = isCompact(size);
    final (_, _, middle) = _road(art);
    final scale = scaleAt(stroke.inMs);
    final fade = _fadeAt(stroke.inMs) * stroke.past;
    final thin = stroke.cymbal || stroke.open;
    final width = _laneWidth(art) * 0.95 * scale;
    final depth = width * 0.27;
    final height = (thin ? 7 : 20) * scale * (compact ? 0.55 : 1);
    final bottom = Offset(
      _xAt(art.centreXOf(lane), scale, middle),
      _yAt(scale, size),
    );
    final top = bottom - Offset(0, height);
    Rect face(Offset centre) =>
        Rect.fromCenter(center: centre, width: width, height: depth);
    final (color, shade) = stroke.foot
        ? (palette.kick, palette.kickShade)
        : thin
        ? (palette.cymbal, palette.cymbalShade)
        : (palette.rightHand, palette.handShade);

    if (stroke.light > 0) {
      canvas.drawOval(
        Rect.fromCenter(center: bottom, width: width * 1.15, height: depth * 2),
        Paint()
          ..color = color.withValues(alpha: 0.8 * stroke.light)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, compact ? 7 : 13),
      );
    }
    canvas.drawPath(
      Path()
        ..moveTo(top.dx - width / 2, top.dy)
        ..lineTo(bottom.dx - width / 2, bottom.dy)
        ..arcTo(face(bottom), math.pi, -math.pi, false)
        ..lineTo(top.dx + width / 2, top.dy)
        ..arcTo(face(top), 0, math.pi, false)
        ..close(),
      Paint()..color = shade.withValues(alpha: fade),
    );
    if (stroke.open) {
      final ink = stroke.foot ? palette.kick : palette.cymbalEdge;
      canvas
        ..drawOval(
          face(top),
          Paint()..color = palette.background.withValues(alpha: fade),
        )
        ..drawOval(
          face(top),
          Paint()
            ..color = ink.withValues(alpha: fade)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.4 * scale * (compact ? 0.6 : 1),
        );
      return;
    }
    canvas.drawOval(face(top), Paint()..color = color.withValues(alpha: fade));
    if (stroke.cymbal) {
      paintCymbalMark(
        canvas,
        top,
        width * 0.11,
        depth * 0.2,
        Paint()
          ..color = palette.cymbalMark.withValues(alpha: fade)
          ..strokeWidth = (compact ? 2 : 3.6) * scale
          ..strokeCap = StrokeCap.round,
      );
    }
  }
}
