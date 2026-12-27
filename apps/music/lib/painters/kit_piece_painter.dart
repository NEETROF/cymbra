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

/// How a small picture of a kit piece looks.
enum KitPieceShape { kick, snare, tom, hiHat, cymbal }

/// A small picture of one piece, for a list (`pic` in
/// `design/music/generator/new.mjs`). Drawn 36 units wide, whatever the size.
class KitPiecePainter extends CustomPainter {
  const KitPiecePainter(this.shape);

  final KitPieceShape shape;

  static const _shell = Color(0xFF7A2333);
  static const _skin = Color(0xFFF3EAD6);
  static const _brass = Color(0xFFD8B45E);
  static const _brassEdge = Color(0xFF8A6F35);

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..scale(size.width / 36);
    switch (shape) {
      case KitPieceShape.kick:
        canvas
          ..drawCircle(Offset.zero, 15, Paint()..color = _shell)
          ..drawCircle(Offset.zero, 12.6, Paint()..color = _skin)
          ..drawCircle(Offset.zero, 3.4, Paint()..color = _shell);
      case KitPieceShape.snare:
        _drum(canvas, rx: 16, ry: 4.4, top: -5, height: 11);
        canvas.drawOval(
          _oval(const Offset(0, -5), 16, 4.4),
          Paint()
            ..color = const Color(0xFFA79F92)
            ..style = PaintingStyle.stroke,
        );
      case KitPieceShape.tom:
        _drum(canvas, rx: 15, ry: 4.6, top: -6, height: 14);
      case KitPieceShape.hiHat:
        _cymbal(canvas);
        final lower = _oval(const Offset(0, 7), 17, 4.2);
        canvas
          ..drawOval(lower, Paint()..color = _brass)
          ..drawOval(
            lower,
            Paint()
              ..color = _brassEdge
              ..style = PaintingStyle.stroke
              ..strokeWidth = .8,
          );
      case KitPieceShape.cymbal:
        _cymbal(canvas);
    }
    canvas.restore();
  }

  static Rect _oval(Offset center, double rx, double ry) =>
      Rect.fromCenter(center: center, width: rx * 2, height: ry * 2);

  void _drum(
    Canvas canvas, {
    required double rx,
    required double ry,
    required double top,
    required double height,
  }) {
    final head = Offset(0, top);
    final shell = Paint()..color = _shell;
    canvas
      ..drawOval(_oval(head + Offset(0, height), rx, ry), shell)
      ..drawRect(Rect.fromLTRB(-rx, top, rx, top + height), shell)
      ..drawOval(_oval(head, rx, ry), Paint()..color = _skin);
  }

  void _cymbal(Canvas canvas) {
    canvas
      ..drawOval(
        _oval(const Offset(0, 2), 17, 4.6),
        Paint()..color = _brassEdge,
      )
      ..drawOval(_oval(Offset.zero, 17, 4.6), Paint()..color = _brass)
      ..drawOval(
        _oval(const Offset(0, -.6), 3.4, 1.5),
        Paint()..color = const Color(0xFFA8842F),
      );
  }

  @override
  bool shouldRepaint(KitPiecePainter old) => old.shape != shape;
}
