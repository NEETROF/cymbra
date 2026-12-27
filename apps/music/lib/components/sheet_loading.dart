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

import '../painters/smufl.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'cards.dart';

/// A sheet whose notes are on their way: empty staves, a word, and a bar that
/// moves without claiming to know how much is left.
///
/// Drawings: `Refonte-etat-lecteur-charge-*`.
class SheetLoading extends StatelessWidget {
  const SheetLoading({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => PaperSurface(
    child: Builder(
      builder: (context) {
        final compact = context.metrics.compact;
        final tokens = context.tokens;
        return Semantics(
          container: true,
          liveRegion: true,
          child: Stack(
            fit: StackFit.expand,
            alignment: Alignment.center,
            children: [
              CustomPaint(
                painter: _EmptyStavesPainter(
                  line: CymbraTokens.staffLine,
                  space: compact ? 6 : 12,
                  margin: compact ? 20 : 48,
                  centres: compact ? const [.24, .66] : const [.2, .5, .8],
                  // The word stands in the middle staff, which stops short.
                  gap: compact ? 140 : 210,
                  gapHeight: compact ? 76 : 116,
                ),
              ),
              Center(
                child: SizedBox(
                  width: compact ? 200 : 300,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: compact ? 14 : 22,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          title,
                          style: context.type.title(
                            compact ? TitleSize.s22 : TitleSize.s36,
                          ),
                        ),
                      ),
                      LinearProgressIndicator(
                        minHeight: compact ? 6 : 8,
                        borderRadius: BorderRadius.circular(Gaps.xs),
                        color: tokens.accent,
                        backgroundColor: tokens.line,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

class _EmptyStavesPainter extends CustomPainter {
  const _EmptyStavesPainter({
    required this.line,
    required this.space,
    required this.margin,
    required this.centres,
    required this.gap,
    required this.gapHeight,
  });

  final Color line;
  final double space;
  final double margin;

  /// Where each staff stands, as a part of the height.
  final List<double> centres;

  /// Half the width, and the height, kept free in the middle.
  final double gap;
  final double gapHeight;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = line
      ..strokeWidth = 1.2;
    final middle = size.width / 2;
    for (final centre in centres) {
      final y0 = size.height * centre;
      for (var i = -2; i <= 2; i++) {
        final y = y0 + i * space;
        if ((y - size.height / 2).abs() < gapHeight / 2) {
          canvas
            ..drawLine(Offset(margin, y), Offset(middle - gap, y), paint)
            ..drawLine(
              Offset(middle + gap, y),
              Offset(size.width - margin, y),
              paint,
            );
        } else {
          canvas.drawLine(
            Offset(margin, y),
            Offset(size.width - margin, y),
            paint,
          );
        }
      }
      Smufl.draw(
        canvas,
        Smufl.gClef,
        margin + space * .8,
        y0 + space,
        space,
        line,
      );
    }
  }

  @override
  bool shouldRepaint(_EmptyStavesPainter old) =>
      old.line != line ||
      old.space != space ||
      old.margin != margin ||
      old.gap != gap;
}
