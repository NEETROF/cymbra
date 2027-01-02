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

import '../layout/device_class.dart';
import '../painters/kit_piece_painter.dart';
import '../painters/mini_keyboard_painter.dart';
import '../painters/timing_painter.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'text_height.dart';
import 'whole_line.dart';

/// How far one note is from its place, on a bar with the good part tinted.
/// Positions go from 0 to 1.
///
/// Drawings: `Refonte-revoir-retard-*`, `Refonte-revoir-attente-*`,
/// `Refonte-batterie-revoir-retard-*`.
class DistanceGauge extends StatelessWidget {
  /// Around the beat: the good part is in the middle.
  const DistanceGauge.around({
    super.key,
    required this.needle,
    required double good,
    required this.value,
    required this.goodLabel,
    required this.otherSide,
  }) : from = .5 - good,
       to = .5 + good,
       centred = true;

  /// From an instant: the good part comes first.
  const DistanceGauge.since({
    super.key,
    required this.needle,
    required double good,
    required this.value,
    required this.goodLabel,
  }) : from = 0,
       to = good,
       centred = false,
       otherSide = null;

  final double needle;
  final double from;
  final double to;
  final bool centred;

  /// The distance in words, in the error colour.
  final String value;
  final String goodLabel;

  /// Name of the side the note is not on.
  final String? otherSide;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final tokens = context.tokens;
    Text words(String text, Color color, {bool strong = false}) => Text(
      text,
      maxLines: 1,
      style: context.type.text(
        compact ? TextSize.s12 : (strong ? TextSize.s16 : TextSize.s15),
        weight: strong ? FontWeight.w700 : FontWeight.w600,
        color: color,
      ),
    );
    final distance = words(value, tokens.error, strong: true);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: heightForText(context, compact ? 18 : 26),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (centred) ...[
                Align(
                  alignment: Alignment.topCenter,
                  child: words(goodLabel, tokens.success),
                ),
                Align(
                  alignment: needle < .5
                      ? Alignment.topRight
                      : Alignment.topLeft,
                  child: words(otherSide!, tokens.mutedText),
                ),
                Align(
                  alignment: needle < .5
                      ? Alignment.topLeft
                      : Alignment.topRight,
                  child: distance,
                ),
              ] else ...[
                Align(
                  alignment: Alignment.topLeft,
                  child: words(goodLabel, tokens.success),
                ),
                Align(
                  alignment: Alignment(needle * 2 - 1, -1),
                  child: distance,
                ),
              ],
            ],
          ),
        ),
        SizedBox(
          height: compact ? 22 : 40,
          child: CustomPaint(
            painter: GaugePainter(
              from: from,
              to: to,
              needle: needle.clamp(0, 1).toDouble(),
              centre: centred ? .5 : null,
              track: tokens.raised,
              good: tokens.success,
              error: tokens.error,
              needleWidth: compact ? 4 : 6,
            ),
          ),
        ),
      ],
    );
  }
}

/// The length written and the length held.
///
/// Drawings: `Refonte-revoir-court-*`.
class HeldLengths extends StatelessWidget {
  const HeldLengths({
    super.key,
    required this.written,
    required this.played,
    required this.ratio,
    required this.length,
  });

  /// Names of the two bars.
  final String written;
  final String played;

  /// Held part of the written length, from 0 to 1.
  final double ratio;

  /// The held length in words.
  final String length;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final tokens = context.tokens;
    final drawn = compact ? 18.0 : 32.0;
    final height = heightForText(context, drawn);
    // Higher bars take their room from the gap between them first.
    final gap = math.max(6.0, (compact ? 13 : 23) - 2 * (height - drawn));
    Widget bar(String name, double part, Color color, [String? words]) => Row(
      children: [
        SizedBox(
          width: compact ? 62 : 100,
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.type.text(
              compact ? TextSize.s13 : TextSize.s17,
              weight: FontWeight.w600,
            ),
          ),
        ),
        Expanded(
          child: Container(
            height: height,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: tokens.raised,
              borderRadius: BorderRadius.circular(height / 3),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: (part * 1000).round().clamp(1, 1000),
                  child: Container(
                    height: height,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(height / 3),
                    ),
                  ),
                ),
                if (part < 1)
                  Expanded(
                    flex: ((1 - part) * 1000).round().clamp(1, 1000),
                    child: Padding(
                      padding: const EdgeInsets.only(left: 10),
                      child: WholeLine(
                        words ?? '',
                        style: context.type.text(
                          compact ? TextSize.s13 : TextSize.s16,
                          weight: FontWeight.w700,
                          color: tokens.error,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: gap,
      children: [
        bar(written, 1, tokens.success),
        bar(played, ratio.clamp(0, 1).toDouble(), tokens.error, length),
      ],
    );
  }
}

/// A kit piece, in a dashed ring when it was not struck.
///
/// Drawings: `Refonte-batterie-revoir-manque-*`.
class KitPiecePicture extends StatelessWidget {
  const KitPiecePicture({super.key, required this.shape, required this.missed});

  final KitPieceShape shape;
  final bool missed;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return Center(
      child: CustomPaint(
        painter: missed
            ? DashedRingPainter(
                color: context.tokens.error,
                width: compact ? 3 : 4,
              )
            : null,
        child: Padding(
          padding: EdgeInsets.all(compact ? 11 : 22),
          child: CustomPaint(
            size: Size.square(compact ? 48 : 84),
            painter: KitPiecePainter(shape),
          ),
        ),
      ),
    );
  }
}

/// The keys a mistake is about.
///
/// Drawings: `Refonte-revoir-manquee-*`, `Refonte-revoir-fausse-*`.
class KeysPicture extends StatelessWidget {
  const KeysPicture({super.key, required this.expected, required this.played});

  final List<({int pitch, String name})> expected;

  /// The wrong key.
  final ({int pitch, String name})? played;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final paper = context.tokens.onPaper;
    final painter = MiniKeyboardPainter(
      keys: [
        for (final key in expected)
          (
            pitch: key.pitch,
            color: paper.accent,
            name: key.name,
            nameColor: null,
          ),
        if (played case final key?)
          (
            pitch: key.pitch,
            color: paper.error,
            name: key.name,
            nameColor: null,
          ),
      ],
      textSize: compact ? 13 : 19,
    );
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          // One octave keeps the drawn keys; more fill the room there is.
          maxWidth: painter.whiteCount > 7
              ? double.infinity
              : (compact ? 220 : 400),
        ),
        child: CustomPaint(
          size: Size(
            double.infinity,
            compact ? 60 : (context.isUpright ? 150 : 104),
          ),
          painter: painter,
        ),
      ),
    );
  }
}
