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

import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';

/// A round action: soft for going back or hearing a note, full for the one
/// thing to touch.
///
/// Drawings: `Refonte-lecon-*` ("Étape précédente", "Écouter").
class RoundAction extends StatelessWidget {
  const RoundAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.main = false,
    this.diameter,
  });

  final IconData icon;

  /// Read aloud, and shown on hover.
  final String label;
  final VoidCallback? onPressed;
  final bool main;
  final double? diameter;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final diameter =
        this.diameter ?? (context.metrics.compact ? CymbraMetrics.touch : 56);
    return SizedBox.square(
      dimension: diameter,
      child: IconButton(
        tooltip: label,
        onPressed: onPressed,
        padding: EdgeInsets.zero,
        iconSize: diameter * (diameter > 60 ? .47 : .5),
        style: IconButton.styleFrom(
          backgroundColor: main ? tokens.accent : tokens.accentSoft,
          foregroundColor: main ? tokens.onAccent : tokens.accent,
        ),
        icon: Icon(icon),
      ),
    );
  }
}

/// An action that must not draw the eye, such as skipping a step.
///
/// Drawings: `Refonte-lecon-*` ("Passer").
class DiscreetButton extends StatelessWidget {
  const DiscreetButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onPressed,
    style: ButtonStyle(
      foregroundColor: WidgetStatePropertyAll(context.tokens.mutedText),
      textStyle: WidgetStatePropertyAll(
        context.type.text(
          context.metrics.compact ? TextSize.s15 : TextSize.s17,
          weight: FontWeight.w600,
        ),
      ),
    ),
    child: Text(label),
  );
}

/// A second action on the paper, in the soft accent of a [RoundAction].
///
/// Drawings: `Refonte-lecon-morceau-deja-*` ("Rejouer").
class SoftButton extends StatelessWidget {
  const SoftButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    onPressed: onPressed,
    style: FilledButton.styleFrom(
      backgroundColor: context.tokens.accentSoft,
      foregroundColor: context.tokens.accent,
      iconColor: context.tokens.accent,
    ),
    icon: Icon(icon),
    label: Text(label),
  );
}

/// One of the things to find: full once found, a dashed outline before.
///
/// Drawings: `Refonte-lecon-accord-*`.
class FoundDisc extends StatelessWidget {
  const FoundDisc({
    super.key,
    required this.label,
    required this.found,
    required this.diameter,
  });

  final String label;
  final bool found;
  final double diameter;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Semantics(
      checked: found,
      child: SizedBox.square(
        dimension: diameter,
        child: CustomPaint(
          painter: _DiscPainter(
            color: found ? tokens.accent : tokens.mutedText,
            full: found,
            stroke: context.metrics.compact ? 2 : 3,
          ),
          child: Center(
            child: FittedBox(
              child: Text(
                label,
                style: context.type.title(
                  context.metrics.compact ? TitleSize.s25 : TitleSize.s46,
                  weight: FontWeight.w700,
                  color: found ? tokens.onAccent : tokens.mutedText,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DiscPainter extends CustomPainter {
  const _DiscPainter({
    required this.color,
    required this.full,
    required this.stroke,
  });

  final Color color;
  final bool full;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    if (full) {
      canvas.drawOval(Offset.zero & size, paint);
      return;
    }
    paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    final circle = (Offset.zero & size).deflate(stroke / 2);
    final dashes = (circle.width * 3.14159 / (stroke * 4)).round();
    final sweep = 2 * 3.14159 / dashes;
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(circle, i * sweep, sweep * .6, false, paint);
    }
  }

  @override
  bool shouldRepaint(_DiscPainter old) =>
      old.color != color || old.full != full || old.stroke != stroke;
}
