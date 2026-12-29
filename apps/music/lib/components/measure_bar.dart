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

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';

import '../painters/label_cache.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';

/// Every measure of the piece side by side: those played, the one being played
/// and those to come. Sliding along it picks a passage.
///
/// A piano piece shows how many notes each measure holds, by its height. A drum
/// piece numbers its measures.
///
/// Drawings: `Refonte-lecteur-*`, `Refonte-batterie-cascade-*`,
/// `Refonte-batterie-page-suivante-*`.
class MeasureBar extends StatefulWidget {
  const MeasureBar({
    super.key,
    required this.notes,
    this.numbered = false,
    required this.current,
    required this.fraction,
    this.range,
    this.onRange,
    required this.label,
  });

  /// Notes of each measure.
  final List<int> notes;
  final bool numbered;

  /// The measure being played, -1 before the first one.
  final int current;

  /// How much of it is played, 0 to 1.
  final double fraction;

  /// The passage being practised: the other measures fade.
  final (int, int)? range;

  /// Called when the finger leaves, with the first and last measures: the same
  /// one after a mere touch.
  final void Function(int first, int last)? onRange;

  /// What a screen reader says.
  final String label;

  static double heightOf(BuildContext context, {required bool numbered}) =>
      switch ((context.metrics.compact, numbered)) {
        (true, true) => 12,
        (true, false) => 14,
        (false, true) => 24,
        (false, false) => 26,
      };

  @override
  State<MeasureBar> createState() => _MeasureBarState();
}

class _MeasureBarState extends State<MeasureBar> {
  int? _from;
  int? _to;

  int _at(double x, double width) => (x / width * widget.notes.length)
      .floor()
      .clamp(0, widget.notes.length - 1);

  (int, int)? get _picked => switch ((_from, _to)) {
    (final from?, final to?) => (math.min(from, to), math.max(from, to)),
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    if (widget.notes.isEmpty) return const SizedBox.shrink();
    final onRange = widget.onRange;
    return Semantics(
      label: widget.label,
      image: true,
      child: SizedBox(
        height: MeasureBar.heightOf(context, numbered: widget.numbered),
        width: double.infinity,
        child: LayoutBuilder(
          builder: (context, box) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            // The passage starts where the finger came down.
            dragStartBehavior: DragStartBehavior.down,
            onTapUp: onRange == null
                ? null
                : (tap) {
                    final at = _at(tap.localPosition.dx, box.maxWidth);
                    onRange(at, at);
                  },
            onHorizontalDragStart: onRange == null
                ? null
                : (drag) => setState(() {
                    _from = _at(drag.localPosition.dx, box.maxWidth);
                    _to = _from;
                  }),
            onHorizontalDragUpdate: onRange == null
                ? null
                : (drag) => setState(
                    () => _to = _at(drag.localPosition.dx, box.maxWidth),
                  ),
            onHorizontalDragCancel: _forget,
            onHorizontalDragEnd: (_) {
              final picked = _picked;
              _forget();
              if (picked != null) onRange?.call(picked.$1, picked.$2);
            },
            // Its own layer: it changes far less often than the notes.
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _MeasuresPainter(
                  notes: widget.notes,
                  numbered: widget.numbered,
                  current: widget.current,
                  fraction: widget.fraction,
                  range: _picked ?? widget.range,
                  played: context.tokens.accent,
                  playing: context.tokens.text,
                  toCome: widget.numbered
                      ? context.tokens.raised
                      : context.tokens.line,
                  onPlayed: context.tokens.onAccent,
                  number: context.type.muted(
                    TextSize.s13,
                    weight: FontWeight.w700,
                    height: 1,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _forget() {
    if (_from == null && _to == null) return;
    setState(() => _from = _to = null);
  }
}

class _MeasuresPainter extends CustomPainter {
  _MeasuresPainter({
    required this.notes,
    required this.numbered,
    required this.current,
    required this.fraction,
    required this.range,
    required this.played,
    required this.playing,
    required this.toCome,
    required this.onPlayed,
    required this.number,
  });

  final List<int> notes;
  final bool numbered;
  final int current;
  final double fraction;
  final (int, int)? range;
  final Color played;
  final Color playing;
  final Color toCome;
  final Color onPlayed;
  final TextStyle number;

  bool _inRange(int i) => range == null || (i >= range!.$1 && i <= range!.$2);

  Color _faded(Color color, int i) =>
      _inRange(i) ? color : color.withValues(alpha: color.a * .35);

  @override
  void paint(Canvas canvas, Size size) {
    final step = size.width / notes.length;
    numbered ? _blocks(canvas, size, step) : _heights(canvas, size, step);
  }

  void _heights(Canvas canvas, Size size, double step) {
    final most = math.max(1, notes.reduce(math.max));
    for (final (i, count) in notes.indexed) {
      final height = math.max(2.0, size.height * count / most);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            step * (i + .12),
            size.height - height,
            step * .76,
            height,
          ),
          const Radius.circular(1),
        ),
        Paint()
          ..color = _faded(
            i < current
                ? played
                : i == current
                ? playing
                : toCome,
            i,
          ),
      );
    }
  }

  void _blocks(Canvas canvas, Size size, double step) {
    final gap = math.min(2.0, step * .12);
    final radius = Radius.circular(math.min(6, size.height / 2));
    for (var i = 0; i < notes.length; i++) {
      final block = Rect.fromLTWH(
        step * i + gap,
        0,
        step - 2 * gap,
        size.height,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(block, radius),
        Paint()..color = _faded(i < current ? played : toCome, i),
      );
      if (i == current && fraction > 0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              block.left,
              0,
              block.width * fraction.clamp(0, 1),
              size.height,
            ),
            radius,
          ),
          Paint()..color = _faded(playing, i),
        );
      }
      if (size.height < 20 || block.width < 10) continue;
      final text = cachedLabel(
        '${i + 1}',
        number,
        number.fontSize!,
        i < current || (i == current && fraction > .5)
            ? onPlayed
            : number.color!,
      );
      // Long pieces have blocks too narrow for their number.
      if (text.width + 4 <= block.width) {
        text.paint(
          canvas,
          Offset(
            block.center.dx - text.width / 2,
            (size.height - text.height) / 2,
          ),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_MeasuresPainter old) =>
      old.current != current ||
      (numbered && old.fraction != fraction) ||
      old.range != range ||
      old.notes != notes ||
      old.numbered != numbered ||
      old.played != played ||
      old.playing != playing ||
      old.toCome != toCome ||
      old.number != number;
}
