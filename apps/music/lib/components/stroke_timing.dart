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

import '../painters/kit_piece_painter.dart';
import '../painters/timing_painter.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'text_height.dart';
import 'whole_line.dart';

/// One kit piece in a [StrokeTiming].
typedef StrokeTimingRow = ({
  KitPieceShape shape,
  String name,

  /// Signed distance of each stroke to its beat, in milliseconds.
  List<double> offsets,

  /// Off the beat on average.
  bool off,

  /// Played by the feet, in the other hand's colour.
  bool feet,
  String verdict,
  String detail,
});

/// Where each stroke of each kit piece fell around the beat. On paper.
///
/// Drawings: `Refonte-batterie-bilan-*`.
class StrokeTiming extends StatelessWidget {
  const StrokeTiming({
    super.key,
    required this.rows,
    this.measures,
    required this.early,
    required this.onBeat,
    required this.late,
    required this.perfectMs,
    required this.goodMs,
    required this.rangeMs,
    required this.maxHeight,
  });

  final List<StrokeTimingRow> rows;

  /// The measures the strokes come from, over the names of the pieces.
  final String? measures;

  /// Names of the two sides and of the middle.
  final String early;
  final String onBeat;
  final String late;
  final double perfectMs;
  final double goodMs;
  final double rangeMs;

  /// With more pieces than fit in it, the rows tighten, then scroll.
  final double maxHeight;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final tokens = context.tokens;
    final names = compact ? 116.0 : 206.0;
    final verdicts = compact ? 108.0 : 176.0;
    final head = heightForText(context, compact ? 20 : 32);
    final wanted = heightForText(context, compact ? 47 : 62);
    final least = heightForText(context, compact ? 34 : 44);
    final height = math.max(
      least,
      math.min(wanted, (maxHeight - head) / math.max(1, rows.length)),
    );
    final small = compact ? TextSize.s12 : TextSize.s15;
    Text words(String text, {Color? color, TextAlign? align, bool? bold}) =>
        Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: align,
          style: context.type.text(
            small,
            weight: bold ?? false ? FontWeight.w700 : FontWeight.w600,
            color: color ?? tokens.mutedText,
          ),
        );
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: math.max(head + least, maxHeight)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: head,
            child: Padding(
              padding: EdgeInsets.only(right: verdicts),
              child: Row(
                children: [
                  SizedBox(
                    width: names,
                    child: switch (measures) {
                      final text? => words(text),
                      null => null,
                    },
                  ),
                  Expanded(child: words(early)),
                  words(onBeat, color: tokens.success, bold: true),
                  Expanded(child: words(late, align: TextAlign.end)),
                ],
              ),
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  for (final (i, row) in rows.indexed)
                    MergeSemantics(
                      child: Container(
                        height: height,
                        decoration: i == 0
                            ? null
                            : BoxDecoration(
                                border: Border(
                                  top: BorderSide(
                                    color: const Color(
                                      0xFFDDD2BC,
                                    ).withValues(alpha: .9),
                                  ),
                                ),
                              ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: names,
                              child: Row(
                                spacing: compact ? 5 : 10,
                                children: [
                                  CustomPaint(
                                    size: Size.square(compact ? 27 : 38),
                                    painter: KitPiecePainter(row.shape),
                                  ),
                                  Expanded(
                                    child: Text(
                                      row.name,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: context.type.text(
                                        compact ? TextSize.s12 : TextSize.s17,
                                        weight: FontWeight.w700,
                                        height: 1.15,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              child: CustomPaint(
                                size: Size.infinite,
                                painter: StrokesPainter(
                                  offsets: row.offsets,
                                  perfectMs: perfectMs,
                                  goodMs: goodMs,
                                  rangeMs: rangeMs,
                                  stroke: row.feet
                                      ? tokens.leftHand
                                      : tokens.rightHand,
                                  off: tokens.error,
                                  onBeat: tokens.success,
                                  strokeWidth: compact ? 2.4 : 3.4,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: verdicts,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: words(
                                      row.verdict,
                                      color: row.off
                                          ? tokens.error
                                          : tokens.success,
                                      bold: true,
                                    ),
                                  ),
                                  WholeLine(
                                    row.detail,
                                    alignment: AlignmentDirectional.centerEnd,
                                    style: context.type.muted(
                                      compact ? TextSize.s12 : TextSize.s14,
                                      weight: FontWeight.w500,
                                      height: 1.2,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
