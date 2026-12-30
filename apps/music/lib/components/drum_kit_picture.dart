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
