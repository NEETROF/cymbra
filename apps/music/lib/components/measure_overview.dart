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
import '../theme/cymbra_type.dart';

/// Every measure of a piece side by side with what is to redo in it: a bar as
/// high as its notes, or a cell with the number for a short drum part.
///
/// Drawings: `Refonte-bilan-*`, `Refonte-revoir-*`, `Refonte-batterie-bilan-*`,
/// `Refonte-batterie-revoir-*`.
class MeasureOverview extends StatelessWidget {
  const MeasureOverview({
    super.key,
    required this.notes,
    required this.redo,
    required this.semanticLabel,
    required this.onSelected,
    this.selected,
    this.shaded,
    this.cursor,
    this.cells = false,
    this.anyMeasure = false,
    this.onPaper = true,
    this.height = 58,
  });

  /// Notes and notes to redo of each measure.
  final List<int> notes;
  final List<int> redo;
  final String semanticLabel;

  /// Called with a measure, from 0: one that has something to redo, unless
  /// [anyMeasure] is set.
  final ValueChanged<int> onSelected;

  /// First and last measure in the strong colour, from 0.
  final (int, int)? selected;

  /// Measures on a tinted ground: those played with Wait Mode.
  final (int, int)? shaded;

  /// Where the review is, in measures from the start.
  final double? cursor;
  final bool cells;
  final bool anyMeasure;

  /// On paper, or on a card of the theme.
  final bool onPaper;

  /// Of the bars or cells, without the numbers under them.
  final double height;

  /// More measures than this do not fit as cells.
  static const int maxCells = 16;

  /// The next measure to select in that direction, for a screen reader.
  int? _step(int by) {
    final from = selected?.$1 ?? (by > 0 ? -1 : redo.length);
    for (var i = from + by; i >= 0 && i < redo.length; i += by) {
      if (anyMeasure || redo[i] > 0) return i;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final labelRoom = compact ? 20.0 : 32.0;
    if (notes.isEmpty) return SizedBox(height: height + labelRoom);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final unit = width / notes.length;
        final strong = [
          if (selected case (final a, final b)) ...[
            for (var i = a; i <= b; i++) i,
          ],
        ];
        final content = Stack(
          clipBehavior: Clip.none,
          children: [
            if (cells)
              for (var i = 0; i < notes.length; i++)
                Positioned(
                  left: i * unit + 3,
                  width: math.max(1, unit - 6),
                  top: 0,
                  height: height,
                  child: _Cell(
                    count: redo[i],
                    strong: strong.contains(i),
                    onPaper: onPaper,
                  ),
                )
            else
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: height,
                child: CustomPaint(
                  painter: _BarsPainter(
                    notes: notes,
                    redo: redo,
                    shaded: shaded,
                    cursor: cursor,
                    cursorWidth: compact ? 2.4 : 3,
                    plain: onPaper
                        ? const Color(0xFFA99E8B)
                        : context.tokens.line,
                    error: context.tokens.error,
                    ground: context.tokens.accent.withValues(alpha: .1),
                    ink: context.tokens.text,
                  ),
                ),
              ),
            for (final label in measureLabels(
              count: notes.length,
              selected: selected,
              redo: redo,
              every: cells,
              // Red numbers on paper; elsewhere, only where the review is.
              stress: onPaper,
              unit: unit,
            ))
              Positioned(
                left: label.centre * unit - 30,
                width: 60,
                top: height + (compact ? 0 : 6),
                child: Text(
                  label.text,
                  textAlign: TextAlign.center,
                  textScaler: MediaQuery.textScalerOf(
                    context,
                  ).clamp(maxScaleFactor: 1.2),
                  style: context.type.text(
                    compact ? TextSize.s12 : TextSize.s14,
                    weight: label.strong ? FontWeight.w700 : FontWeight.w500,
                    color: !label.strong
                        ? context.tokens.mutedText
                        : (onPaper
                              ? context.tokens.error
                              : context.tokens.text),
                  ),
                ),
              ),
          ],
        );
        final next = _step(1);
        final previous = _step(-1);
        final value = switch (selected) {
          null => '',
          (final a, final b) => a == b ? '${a + 1}' : '${a + 1}–${b + 1}',
        };
        return Semantics(
          container: true,
          slider: true,
          label: semanticLabel,
          value: value,
          // Both or neither: a value to go to needs one to come from.
          increasedValue: value.isEmpty || next == null ? null : '${next + 1}',
          decreasedValue: value.isEmpty || previous == null
              ? null
              : '${previous + 1}',
          onIncrease: next == null ? null : () => onSelected(next),
          onDecrease: previous == null ? null : () => onSelected(previous),
          child: ExcludeSemantics(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (details) {
                final measure = _nearest(details.localPosition.dx / unit, unit);
                if (measure != null) onSelected(measure);
              },
              child: SizedBox(
                height: math.max(height + labelRoom, CymbraMetrics.touch),
                child: content,
              ),
            ),
          ),
        );
      },
    );
  }

  /// The measure with something to redo under the finger, or within half a
  /// touch area of it: the bars of a long piece are thin.
  int? _nearest(double at, double unit) {
    int? best;
    var distance = CymbraMetrics.touch / 2;
    for (var i = 0; i < redo.length; i++) {
      if (redo[i] == 0 && !anyMeasure) continue;
      final d = (at - i - .5).abs() * unit - unit / 2;
      if (d < distance) {
        distance = d;
        best = i;
      }
    }
    return best;
  }
}

/// A number under the measures. [centre] is in measures from the start.
typedef MeasureLabel = ({double centre, String text, bool strong});

/// The numbers to write under [count] measures of [unit] pixels: the chosen
/// ones, the first, the last, those with the most to redo, then every eighth
/// one where there is room.
List<MeasureLabel> measureLabels({
  required int count,
  required List<int> redo,
  required double unit,
  (int, int)? selected,
  bool every = false,
  bool stress = true,
}) {
  final chosen = selected;
  if (every) {
    return [
      for (var i = 0; i < count; i++)
        (
          centre: i + .5,
          text: '${i + 1}',
          strong: chosen != null && i >= chosen.$1 && i <= chosen.$2,
        ),
    ];
  }
  final labels = <MeasureLabel>[];
  void add(double centre, String text, double gap, {bool strong = false}) {
    if (labels.any(
      (l) =>
          (l.centre - centre).abs() < gap ||
          (l.centre - centre).abs() * unit < 26,
    )) {
      return;
    }
    labels.add((centre: centre, text: text, strong: strong));
  }

  if (chosen case (final a, final b)) {
    add(
      (a + b + 1) / 2,
      a == b ? '${a + 1}' : '${a + 1}–${b + 1}',
      0,
      strong: true,
    );
  }
  add(.5, '1', 0);
  add(count - .5, '$count', 0);
  final hard = [
    for (var i = 0; i < count; i++)
      if (redo[i] > 0) i,
  ]..sort((a, b) => redo[b].compareTo(redo[a]));
  for (final i in hard.take(4)) {
    add(i + .5, '${i + 1}', 2, strong: stress && redo[i] > 1);
  }
  for (var i = 8; i < count; i += 8) {
    add(i - .5, '$i', 4);
  }
  labels.sort((a, b) => a.centre.compareTo(b.centre));
  return labels;
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.count,
    required this.strong,
    required this.onPaper,
  });

  final int count;
  final bool strong;
  final bool onPaper;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: strong
            ? tokens.error
            : (onPaper ? const Color(0xFFE3D8C2) : tokens.raised),
        borderRadius: BorderRadius.circular(compact ? 6 : (onPaper ? 8 : 10)),
      ),
      child: Text(
        '$count',
        style: context.type.text(
          compact ? TextSize.s14 : (onPaper ? TextSize.s17 : TextSize.s20),
          weight: FontWeight.w700,
          color: strong ? tokens.onError : null,
        ),
      ),
    );
  }
}

class _BarsPainter extends CustomPainter {
  const _BarsPainter({
    required this.notes,
    required this.redo,
    required this.shaded,
    required this.cursor,
    required this.cursorWidth,
    required this.plain,
    required this.error,
    required this.ground,
    required this.ink,
  });

  final List<int> notes;
  final List<int> redo;
  final (int, int)? shaded;
  final double? cursor;
  final double cursorWidth;
  final Color plain;
  final Color error;
  final Color ground;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / notes.length;
    void rect(double l, double t, double r, double b, Color color) =>
        canvas.drawRect(Rect.fromLTRB(l, t, r, b), Paint()..color = color);
    if (shaded case (final a, final b)) {
      rect(a * unit, -6, (b + 1) * unit, size.height + 6, ground);
    }
    var most = 1;
    for (var i = 0; i < notes.length; i++) {
      most = math.max(most, math.max(notes[i], redo[i]));
    }
    for (var i = 0; i < notes.length; i++) {
      final left = (i + .1) * unit;
      final right = (i + .9) * unit;
      final wrong = size.height * redo[i] / most;
      final all = size.height * math.max(notes[i], redo[i]) / most;
      rect(left, size.height - all, right, size.height - wrong, plain);
      if (redo[i] > 0) {
        rect(left, size.height - wrong, right, size.height, error);
      }
    }
    if (cursor case final at?) {
      canvas.drawLine(
        Offset(at * unit, -2),
        Offset(at * unit, size.height + 2),
        Paint()
          ..color = ink
          ..strokeWidth = cursorWidth
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) =>
      old.notes != notes ||
      old.redo != redo ||
      old.shaded != shaded ||
      old.cursor != cursor ||
      old.plain != plain ||
      old.error != error ||
      old.ink != ink;
}
