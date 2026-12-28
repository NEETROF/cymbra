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

import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';

/// The small kit of the home card, cut at the bottom by the card. Its colours
/// are those of real drums and do not follow the theme.
///
/// Drawings: `Refonte-batterie-accueil-provisoire-*`.
class DrumKitPicture extends StatelessWidget {
  const DrumKitPicture({super.key, required this.width});

  final double width;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size(width, width * .61),
      painter: _KitPainter(edge: Theme.of(context).colorScheme.surface),
    ),
  );
}

class _KitPainter extends CustomPainter {
  const _KitPainter({required this.edge});

  /// Separates the snare from what is behind it.
  final Color edge;

  static const _stand = Color(0xFF8D8595);
  static const _cymbal = Color(0xFFD8B45E);
  static const _cymbalSide = Color(0xFF8A6F35);
  static const _cymbalBell = Color(0xFFA8842F);
  static const _shell = Color(0xFF7A2333);
  static const _rim = Color(0xFFCFC7B8);
  static const _head = Color(0xFFFBF6EA);

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..scale(size.width / 200);
    void oval(double x, double y, double rx, double ry, Color color) =>
        canvas.drawOval(
          Rect.fromCenter(center: Offset(x, y), width: rx * 2, height: ry * 2),
          Paint()..color = color,
        );
    void stand(double x, double y) => canvas.drawLine(
      Offset(x, y),
      Offset(x, 126),
      Paint()
        ..color = _stand
        ..strokeWidth = 2,
    );
    void cymbal(double x, double y, double rx) {
      stand(x, y);
      oval(x, y + 1.63, rx, rx / 5, _cymbalSide);
      oval(x, y, rx, rx / 5, _cymbal);
      oval(x, y - .61, rx / 5, rx * .07, _cymbalBell);
    }

    cymbal(167.35, 49.04, 24.49);
    cymbal(26.53, 79.65, 18.37);

    oval(104.08, 102.87, 35.71, 35.71, _shell);
    oval(104.08, 102.87, 32.65, 32.65, _rim);
    oval(104.08, 102.87, 31.43, 31.43, _head);
    oval(104.08, 102.87, 7.86, 7.86, _shell.withValues(alpha: .85));

    stand(56.12, 93.94);
    final snare = Path()
      ..moveTo(37.76, 95.98)
      ..relativeLineTo(0, 12.24)
      ..relativeArcToPoint(
        const Offset(36.73, 0),
        radius: const Radius.elliptical(18.37, 4.78),
        clockwise: false,
      )
      ..relativeLineTo(0, -12.24)
      ..close();
    canvas
      ..drawPath(snare, Paint()..color = _shell)
      ..drawPath(
        snare,
        Paint()
          ..color = edge
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    oval(56.12, 95.98, 18.37, 4.78, _rim);
    oval(56.12, 95.98, 16.94, 3.86, _head);
  }

  @override
  bool shouldRepaint(_KitPainter former) => former.edge != edge;
}

/// The kit of the first day, seen closer. It fills its width and is cut at the
/// bottom.
///
/// Drawings: `Refonte-batterie-accueil-provisoire-vide-*`.
class BigDrumKitPicture extends StatelessWidget {
  const BigDrumKitPicture({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.infinite,
      painter: _BigKitPainter(
        stand: context.tokens.line,
        compact: context.metrics.compact,
      ),
    ),
  );
}

class _BigKitPainter extends CustomPainter {
  const _BigKitPainter({required this.stand, required this.compact});

  final Color stand;
  final bool compact;

  static const _shell = Color(0xFF7A2333);
  static const _shellSide = Color(0xFF4F1521);
  static const _rim = Color(0xFFCFC7B8);
  static const _rimSide = Color(0xFFA79F92);
  static const _hoop = Color(0xFFE6DECF);
  static const _head = Color(0xFFF7F1E3);
  static const _patch = Color(0xFFE3D8C2);
  static const _cymbal = Color(0xFFDCCB9F);
  static const _cymbalSide = Color(0xFF8A7647);
  static const _groove = Color(0xFFA8925E);
  static const _bell = Color(0xFFB79F66);

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn at .76 on a phone, and smaller still where there is no room.
    final drawn = compact ? const Size(278, 108) : const Size(368, 122);
    final fit = math.min(
      1.0,
      math.min(size.width / drawn.width, size.height / drawn.height),
    );
    final scale = (compact ? .7586 : 1.0) * fit;
    // The bass drum and the stands are on the floor, the bottom of the card. The
    // drawings show more or less of the stands, up to the tallest of them;
    // beyond, the kit stays whole and the room is left above it.
    final floor = size.height / scale;
    final tallest = compact ? 109 / .7586 : 170.0;
    final crash = (compact ? 18.77 : 40.68) + math.max(0.0, floor - tallest);
    canvas
      ..clipRect(Offset.zero & size)
      ..translate(size.width / 2, 0)
      ..scale(scale);
    Rect oval(double x, double y, double rx, double ry) =>
        Rect.fromCenter(center: Offset(x, y), width: rx * 2, height: ry * 2);
    void fill(Rect rect, Color color) =>
        canvas.drawOval(rect, Paint()..color = color);
    void cymbal(double x, double y, double rx, double ry) {
      canvas.drawLine(
        Offset(x, y),
        Offset(x, floor),
        Paint()
          ..color = stand
          ..strokeWidth = 2.32,
      );
      fill(oval(x, y + 1.45, rx, ry), _cymbalSide);
      fill(oval(x, y, rx, ry), _cymbal);
      final groove = Paint()
        ..color = _groove
        ..style = PaintingStyle.stroke;
      for (final part in const [.8, .6, .42]) {
        canvas.drawOval(oval(x, y, rx * part, ry * part), groove);
      }
      fill(oval(x, y - 1.16, rx * .18, ry * .3), _bell);
    }

    fill(oval(32, floor + 12.76, 95.7, 95.7), _shell);
    fill(oval(32, floor + 12.76, 91.64, 91.64), _shellSide);
    fill(oval(32, floor + 12.76, 88.74, 88.74), _head);
    fill(oval(32, floor - 13.92, 11.6, 11.6), _patch);
    cymbal(92, crash, 64.96, 13.92);
    cymbal(-98, crash + 3.48, 53.36, 12.18);

    final snare = crash + 30.16;
    const radius = Radius.elliptical(59.16, 15.66);
    Path band(double from, double to) => Path()
      ..moveTo(-105.16, from)
      ..lineTo(-105.16, to)
      ..arcToPoint(Offset(13.16, to), radius: radius, clockwise: false)
      ..lineTo(13.16, from)
      ..arcToPoint(Offset(-105.16, from), radius: radius)
      ..close();
    canvas
      ..drawPath(band(snare, snare + 38.28), Paint()..color = _shell)
      ..drawPath(band(snare + 34.22, snare + 38.28), Paint()..color = _rim);
    fill(oval(-46, snare + 2.32, 59.16, 15.66), _rimSide);
    fill(oval(-46, snare, 59.16, 15.66), _hoop);
    fill(oval(-46, snare, 55.1, 13.92), _head);
  }

  @override
  bool shouldRepaint(_BigKitPainter former) =>
      former.stand != stand || former.compact != compact;
}
