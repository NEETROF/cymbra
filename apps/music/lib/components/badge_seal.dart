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

import '../painters/smufl.dart';
import '../theme/cymbra_tokens.dart';

/// The seal of a badge: a sign of musical notation in an ivory disc.
///
/// [badgeId] is the track of a badge that has levels, else its own key. It only
/// picks the sign: names, thresholds and texts come from the server, and a badge
/// this version does not know gets a plain note.
///
/// Drawings: `Refonte-profil-*`, `Refonte-badges-*`, `Refonte-badge-obtenu-*`.
class BadgeSeal extends StatelessWidget {
  const BadgeSeal({
    super.key,
    required this.badgeId,
    required this.size,
    this.progress,
    this.locked = false,
  });

  final String badgeId;
  final double size;

  /// The way already done, from 0 to 1. Null draws a closed ring.
  final double? progress;

  /// Not started yet: the disc is off.
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final ink = tokens.onPaper;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _SealPainter(
            sign: _signs[badgeId] ?? _unknown,
            disc: locked ? tokens.raised : tokens.paper,
            ring: locked ? tokens.mutedText : ink.rightHand,
            ink: locked ? tokens.text : ink.text,
            progress: locked ? null : progress,
          ),
        ),
      ),
    );
  }
}

/// A sign, its size and how far below the centre its baseline sits, both as a
/// part of the diameter (values of the drawings).
typedef _Sign = ({String glyph, double size, double dy});

const _Sign _unknown = (glyph: Smufl.noteQuarterUp, size: .46, dy: .17);

const Map<String, _Sign> _signs = {
  'first_performance': (glyph: Smufl.gClef, size: .4, dy: .1),
  'performer': (glyph: Smufl.note8thUp, size: .46, dy: .17),
  'repertoire': (glyph: Smufl.noteQuarterUp, size: .46, dy: .17),
  'virtuoso': (glyph: '\u{E566}', size: .5, dy: .1),
  'regular': (glyph: '\u{E040}', size: .4, dy: .2),
  'streak': (glyph: '\u{E4C0}', size: .52, dy: .09),
  'contender': (glyph: '\u{E4A0}', size: .7, dy: .05),
  'first_note': (glyph: '\u{E522}', size: .6, dy: .1),
  'student': (glyph: Smufl.cClef, size: .38, dy: .02),
  'podium': (glyph: '\u{E4AC}', size: .6, dy: .12),
  'season_laureate': (glyph: '\u{E047}', size: .42, dy: .14),
  'publisher': (glyph: '\u{E048}', size: .4, dy: .14),
  'sound_donor': (glyph: Smufl.fClef, size: .42, dy: -.07),
  'curator': (glyph: '\u{E52D}', size: .44, dy: .07),
  'sharp_ear': (glyph: '\u{E520}', size: .56, dy: .05),
  'trailblazer': (glyph: Smufl.accidentalSharp, size: .46, dy: 0),
};

class _SealPainter extends CustomPainter {
  const _SealPainter({
    required this.sign,
    required this.disc,
    required this.ring,
    required this.ink,
    required this.progress,
  });

  final _Sign sign;
  final Color disc;
  final Color ring;
  final Color ink;
  final double? progress;

  @override
  void paint(Canvas canvas, Size size) {
    final d = size.shortestSide;
    final centre = size.center(Offset.zero);
    canvas.drawCircle(centre, d / 2, Paint()..color = disc);

    final radius = d / 2 * .86;
    final thin = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.2, .028 * d)
      ..color = progress == null ? ring : ring.withValues(alpha: .28);
    canvas.drawCircle(centre, radius, thin);
    if (progress case final progress? when progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: centre, radius: radius),
        -math.pi / 2,
        2 * math.pi * progress.clamp(0, 1),
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = math.max(3, .06 * d)
          ..color = ring,
      );
    }

    final text = TextPainter(
      text: TextSpan(
        text: sign.glyph,
        style: TextStyle(
          fontFamily: Smufl.fontFamily,
          fontSize: sign.size * d,
          color: ink,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final baseline = text.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    text
      ..paint(
        canvas,
        Offset(centre.dx - text.width / 2, centre.dy + sign.dy * d - baseline),
      )
      ..dispose();
  }

  @override
  bool shouldRepaint(_SealPainter old) =>
      old.sign != sign ||
      old.disc != disc ||
      old.ring != ring ||
      old.ink != ink ||
      old.progress != progress;
}
