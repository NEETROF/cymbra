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
import 'sign_bubble.dart';

/// A ring that fills, green once it is full.
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.value,
    required this.size,
    required this.stroke,
    this.track,
  });

  /// From 0 to 1.
  final double value;

  /// Across, stroke included.
  final double size;
  final double stroke;

  /// What is not filled yet, the raised surface when left out.
  final Color? track;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return SizedBox.square(
      dimension: size,
      child: CircularProgressIndicator(
        value: value,
        strokeWidth: stroke,
        strokeAlign: BorderSide.strokeAlignInside,
        strokeCap: value == 0 ? StrokeCap.butt : StrokeCap.round,
        backgroundColor: track ?? tokens.raised,
        color: value >= 1 ? tokens.success : tokens.accent,
      ),
    );
  }
}

/// How long a piece was played today, before the words that say how long is
/// left.
///
/// Drawings: `Refonte-seance-morceau-commence-*`.
class PracticeRing extends StatelessWidget {
  const PracticeRing({super.key, required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return ProgressRing(
      value: value,
      size: compact ? 15 : 19.5,
      stroke: compact ? 3 : 3.5,
      track: context.tokens.line,
    );
  }
}

/// The same ring in the bar of the player, around a note. A check once the
/// piece is done.
///
/// Drawings: `Refonte-lecteur-seance-anneau-*`, `Refonte-lecteur-seance-faite-*`.
class PracticeDial extends StatelessWidget {
  const PracticeDial({super.key, required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    if (value >= 1) {
      return Icon(
        Icons.check_circle,
        size: compact ? 28 : 32,
        color: tokens.success,
      );
    }
    return Stack(
      alignment: Alignment.center,
      children: [
        TweenAnimationBuilder(
          tween: Tween(end: value),
          duration: const Duration(milliseconds: 600),
          builder: (context, value, _) => ProgressRing(
            value: value,
            size: compact ? 27.5 : 32,
            stroke: compact ? 3.5 : 4,
          ),
        ),
        Icon(Icons.music_note, size: compact ? 14 : 16, color: tokens.accent),
      ],
    );
  }
}

/// What the ring of the player means, on a long press.
///
/// Drawings: `Refonte-lecteur-seance-bulle-*`.
class PracticeBubble extends StatelessWidget {
  const PracticeBubble({
    super.key,
    required this.title,
    required this.text,
    required this.left,
    required this.close,
    required this.onClose,
  });

  final String title;
  final String text;

  /// How long is left to play.
  final String left;
  final String close;
  final VoidCallback onClose;

  static double widthOf(BuildContext context) =>
      context.metrics.compact ? 330 : 440;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final margin = compact ? 16.0 : 24.0;
    return HelpBubbleSurface(
      padding: EdgeInsets.fromLTRB(
        margin,
        compact ? 6 : 16,
        margin,
        compact ? 12 : 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HelpBubbleHeader(title: title, close: close, onClose: onClose),
          HelpBubbleText(text),
          SizedBox(height: compact ? 6 : 14),
          Text(
            left,
            style: context.type.text(
              compact ? TextSize.s14 : TextSize.s17,
              weight: FontWeight.w700,
              color: context.tokens.accent,
            ),
          ),
        ],
      ),
    );
  }
}
