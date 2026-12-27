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

import 'package:flutter/rendering.dart';

import '../theme/picture_colors.dart';

enum KitPieceShape { hiHat, cymbal, drum, kick }

/// A piece of the kit, small, in front of its name.
///
/// Drawings: `Refonte-batterie-reglages-jouer-*`.
class KitPiecePicture extends CustomPainter {
  const KitPiecePicture(this.shape);

  final KitPieceShape shape;

  /// Size the shapes below are written for.
  static const _drawn = Size(44, 56);

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..scale(size.width / _drawn.width)
      ..translate(-_drawn.width / 2, -_drawn.height / 2);
    void oval(double y, double rx, double ry, Color color, {Color? edge}) {
      final box = Rect.fromCenter(
        center: Offset(22, y),
        width: 2 * rx,
        height: 2 * ry,
      );
      canvas.drawOval(box, Paint()..color = color);
      if (edge != null) {
        canvas.drawOval(
          box,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = edge,
        );
      }
    }

    switch (shape) {
      case KitPieceShape.hiHat || KitPieceShape.cymbal:
        oval(30, 17, 4.6, PictureColors.brassEdge);
        oval(28, 17, 4.6, PictureColors.brass);
        oval(27.4, 3.4, 1.5, PictureColors.brassBell);
        if (shape == KitPieceShape.hiHat) {
          oval(35, 17, 4.2, PictureColors.brass, edge: PictureColors.brassEdge);
        }
      case KitPieceShape.drum:
        canvas.drawPath(
          Path()
            ..moveTo(6, 23)
            ..lineTo(6, 34)
            ..arcToPoint(
              const Offset(38, 34),
              radius: const Radius.elliptical(16, 4.4),
              clockwise: false,
            )
            ..lineTo(38, 23)
            ..close(),
          Paint()..color = PictureColors.lacquer,
        );
        oval(23, 16, 4.4, PictureColors.skin, edge: PictureColors.skinEdge);
      case KitPieceShape.kick:
        oval(28, 15, 15, PictureColors.lacquer);
        oval(28, 12.6, 12.6, PictureColors.skin);
        oval(28, 3.4, 3.4, PictureColors.lacquer);
    }
  }

  @override
  bool shouldRepaint(KitPiecePicture old) => old.shape != shape;
}
