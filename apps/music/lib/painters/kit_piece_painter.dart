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

import '../state/drum_kit.dart';

const Color _brass = Color(0xFFD8B45E);
const Color _brassShade = Color(0xFF8A6F35);
const Color _shell = Color(0xFF7A2333);
const Color _head = Color(0xFFF3EAD6);

/// A small picture of one kit piece: two cymbals for the hi-hat, one for the
/// others, a drum seen from the front for the kick and from above for the rest.
///
/// Drawings: `Refonte-batterie-bilan-*`, `Refonte-batterie-revoir-manque-*`.
class KitPiecePainter extends CustomPainter {
  const KitPiecePainter(this.pieceId);

  final String pieceId;

  static const _cymbals = {
    'kitPieceRide',
    'kitPieceCrash',
    'kitPieceCrash2',
    'kitPieceSplash',
    'kitPieceChina',
  };

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn 36 wide and scaled to the space.
    final q = size.shortestSide / 36;
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..scale(q);
    void oval(double y, double rx, double ry, Color color, [double? stroke]) =>
        canvas.drawOval(
          Rect.fromCenter(center: Offset(0, y), width: rx * 2, height: ry * 2),
          Paint()
            ..color = color
            ..style = stroke == null ? PaintingStyle.fill : PaintingStyle.stroke
            ..strokeWidth = stroke ?? 0,
        );
    final hiHat = pieceId == 'kitPieceHiHat';
    if (hiHat || _cymbals.contains(pieceId)) {
      if (hiHat) canvas.translate(0, -3);
      oval(2, 17, 4.6, _brassShade);
      oval(0, 17, 4.6, _brass);
      oval(-.6, 3.4, 1.5, const Color(0xFFA8842F));
      if (hiHat) {
        oval(7, 17, 4.2, _brass);
        oval(7, 17, 4.2, _brassShade, .8);
      }
    } else if (pieceId == kKickPieceId) {
      oval(0, 15, 15, _shell);
      oval(0, 12.6, 12.6, _head);
      oval(0, 3.4, 3.4, _shell);
    } else {
      canvas.drawPath(
        Path()
          ..moveTo(-16, -5)
          ..lineTo(-16, 6)
          ..arcToPoint(
            const Offset(16, 6),
            radius: const Radius.elliptical(16, 4.4),
            clockwise: false,
          )
          ..lineTo(16, -5)
          ..close(),
        Paint()..color = _shell,
      );
      oval(-5, 16, 4.4, _head);
      oval(-5, 16, 4.4, const Color(0xFFA79F92), 1);
    }
  }

  @override
  bool shouldRepaint(KitPiecePainter old) => old.pieceId != pieceId;
}
