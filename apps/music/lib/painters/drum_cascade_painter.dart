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

import 'package:flutter/material.dart';

import 'drum_kit_art.dart';
import 'drum_surface_painter.dart';
import 'label_cache.dart';

/// The drum cascade: one column for each piece of the kit the score uses.
///
/// Drawings: `Refonte-batterie-cascade-*`, `Refonte-batterie-grand-kit-*`.
class DrumCascadePainter extends DrumSurfacePainter {
  const DrumCascadePainter(super.data);

  /// A large kit plays faster figures: less time in view, more room for each.
  @override
  double lookAheadMs(Size size) => kitArtFor(size).isLarge ? 3000 : 3500;

  double _lift(Size size) => isCompact(size) ? 9 : 18;

  double _yOf(double inMs, Size size) =>
      hitLineY(size) * (1 - inMs / lookAheadMs(size));

  /// Centre of the stroke due in [inMs]: it stands on the line of its beat,
  /// which meets the hit line when it is time to strike.
  double strokeY(double inMs, Size size) => _yOf(inMs, size) - _lift(size);

  /// Height of a stroke, lower when they follow each other closely.
  double strokeHeight(Size size) {
    final most = isCompact(size) ? 12.5 : 27.0;
    if (data.gapMs <= 0) return most;
    final apart = data.gapMs * hitLineY(size) / lookAheadMs(size);
    return (apart * 0.68).clamp(most * 0.3, most);
  }

  @override
  void paintBackdrop(Canvas canvas, Size size, DrumKitArt art) {
    final hit = hitLineY(size);
    canvas.drawRect(
      Rect.fromLTRB(0, 0, size.width, hit),
      Paint()..color = palette.background,
    );
    final band = Paint()..color = palette.lane;
    for (var i = 0; i < data.lanes.length; i++) {
      canvas.drawRect(
        Rect.fromLTRB(
          art.centreXOf(i) - art.laneWidth / 2,
          0,
          art.centreXOf(i) + art.laneWidth / 2,
          hit,
        ),
        band,
      );
    }
  }

  @override
  void paintRule(
    Canvas canvas,
    Size size,
    DrumKitArt art,
    double inMs, {
    int? measure,
  }) {
    final compact = isCompact(size);
    final y = _yOf(inMs, size);
    final (from, to) = art.span;
    final overhang = measure == null ? 0.0 : (compact ? 6.0 : 16.0);
    canvas.drawLine(
      Offset(from - overhang, y),
      Offset(to, y),
      Paint()
        ..color = measure == null ? palette.edge : palette.mutedText
        ..strokeWidth = measure == null ? 1 : (compact ? 1.4 : 2),
    );
    if (measure != null) {
      paintMeasure(
        canvas,
        size,
        measure,
        Offset(from - overhang - (compact ? 4 : 10), y),
      );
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
    final height = isCompact(size) ? 5.0 : 10.0;
    final (from, to) = art.span;
    final bar = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset((from + to) / 2, strokeY(inMs, size)),
        width: to - from,
        height: height,
      ),
      Radius.circular(height / 2),
    );
    if (light > 0) _glow(canvas, size, bar, palette.kick, light);
    canvas.drawRRect(bar, Paint()..color = palette.kick);
  }

  void _glow(Canvas canvas, Size size, RRect shape, Color color, double light) {
    canvas.drawRRect(
      shape.inflate(2),
      Paint()
        ..color = color.withValues(alpha: light)
        ..maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          isCompact(size) ? 6 : 11,
        ),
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
    final full = strokeHeight(size);
    final height = stroke.cymbal ? full * 0.86 : full;
    final width = art.laneWidth * (art.isLarge ? 0.94 : 0.92);
    final centre = Offset(art.centreXOf(lane), strokeY(stroke.inMs, size));
    final box = RRect.fromRectAndRadius(
      Rect.fromCenter(center: centre, width: width, height: height),
      Radius.circular(
        stroke.cymbal
            ? height / 2
            : (compact ? 4 : 7) * full / (compact ? 12.5 : 27),
      ),
    );
    final color = stroke.foot
        ? palette.kick
        : stroke.cymbal
        ? palette.cymbal
        : palette.rightHand;
    if (stroke.light > 0) _glow(canvas, size, box, color, stroke.light);
    // Its own edge keeps it apart from the kick bar behind it.
    canvas.drawRRect(
      box.inflate(full * 0.09),
      Paint()..color = palette.background,
    );
    final line = compact ? 1.8 : 2.6;
    if (stroke.open) {
      final edge = compact ? 2.0 : 3.0;
      final ink = stroke.foot ? palette.kick : palette.cymbalEdge;
      canvas.drawRRect(
        box.deflate(edge / 2),
        Paint()
          ..color = ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = edge,
      );
      if (compact || height < 18 || data.openLabel.isEmpty) return;
      final label = cachedLabel(
        data.openLabel,
        data.kit.labelStyle.copyWith(fontWeight: FontWeight.w700),
        13,
        ink,
      );
      label.paint(canvas, centre - Offset(label.width, label.height) / 2);
      return;
    }
    canvas.drawRRect(box, Paint()..color = color);
    if (stroke.cymbal) {
      final arm = height * 0.24;
      paintCymbalMark(
        canvas,
        centre,
        arm,
        arm,
        Paint()
          ..color = palette.cymbalMark
          ..strokeWidth = line,
      );
    }
  }
}
