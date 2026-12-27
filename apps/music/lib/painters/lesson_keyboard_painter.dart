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

import 'package:flutter/foundation.dart' show mapEquals, setEquals;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show SemanticsProperties;

import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import '../theme/play_palette.dart';
import 'piano_layout.dart';
import 'smufl.dart';

/// Two octaves or so of piano for a lesson: large keys, each state in one full
/// colour, and the awaited key outlined rather than filled, so a hint never
/// looks like an answer.
///
/// Drawings: `Refonte-lecon-jouer-*`, `Refonte-lecon-aide-*`,
/// `Refonte-lecon-accord-*`.
class LessonKeyboardPainter extends CustomPainter {
  const LessonKeyboardPainter({
    required this.tokens,
    required this.palette,
    required this.layout,
    required this.compact,
    this.hinted = const {},
    this.selected = const {},
    this.correct = const {},
    this.wrong = const {},
    this.labels = const {},
    this.enlarged = false,
    this.pulse = 0,
    this.nameOf,
    this.onKey,
  });

  /// Ink colours: a key is ivory in both themes.
  final CymbraTokens tokens;
  final PlayPalette palette;
  final PianoLayout layout;
  final bool compact;

  final Set<int> hinted;
  final Set<int> selected;
  final Set<int> correct;
  final Set<int> wrong;
  final Map<int, String> labels;

  /// A few keys shown larger than life, with larger names.
  final bool enlarged;

  /// From 0 to 1: how much the hint breathes out.
  final double pulse;

  /// Name of a key for a screen reader, and what touching it does.
  final String Function(int pitch)? nameOf;
  final ValueChanged<int>? onKey;

  /// Behind the keys, seen between them.
  static const Color bed = Color(0xFF1A151F);

  static const double _blackHeight = .6;

  Color? _lit(int pitch) => wrong.contains(pitch)
      ? tokens.error
      : correct.contains(pitch)
      ? tokens.success
      : selected.contains(pitch)
      ? tokens.accent
      : null;

  RRect _keyRect(int pitch, Size size) {
    final key = layout.keyRect(pitch);
    if (PianoLayout.isBlack(pitch)) {
      return RRect.fromRectAndRadius(
        Rect.fromLTRB(
          key.left,
          -8,
          key.left + key.width,
          size.height * _blackHeight,
        ),
        Radius.circular(compact ? 4 : 6),
      );
    }
    return RRect.fromRectAndRadius(
      Rect.fromLTRB(
        key.left + .8,
        -10,
        key.left + key.width - .8,
        size.height - 2,
      ),
      Radius.circular(compact ? 6 : 9),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          Radius.circular(compact ? 10 : 16),
        ),
      )
      ..drawRect(Offset.zero & size, Paint()..color = bed);
    final pitches = [
      for (var p = layout.lowPitch; p <= layout.highPitch; p++) p,
    ];
    final keys = [
      ...pitches.where((p) => !PianoLayout.isBlack(p)),
      ...pitches.where(PianoLayout.isBlack),
    ];
    for (final pitch in keys) {
      final black = PianoLayout.isBlack(pitch);
      final rect = _keyRect(pitch, size);
      final lit = _lit(pitch);
      canvas.drawRRect(
        rect,
        Paint()..color = lit ?? (black ? palette.blackKey : palette.whiteKey),
      );
      if (lit == null && hinted.contains(pitch)) {
        final stroke = (compact ? 3.0 : 4.0) * (1 + .5 * pulse);
        canvas.drawRRect(
          rect.deflate(stroke / 2 + 1),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = stroke
            // The ink violet would vanish on a black key.
            ..color = black ? CymbraTokens.dark.accent : tokens.accent,
        );
      }
    }
    for (final MapEntry(key: pitch, value: label) in labels.entries) {
      if (layout.contains(pitch)) _paintLabel(canvas, size, pitch, label);
    }
  }

  void _paintLabel(Canvas canvas, Size size, int pitch, String label) {
    final black = PianoLayout.isBlack(pitch);
    final rect = _keyRect(pitch, size);
    final style = CymbraType(tokens)
        .title(
          enlarged
              ? (compact ? TitleSize.s20 : TitleSize.s34)
              : (compact ? TitleSize.s15 : TitleSize.s22),
          weight: FontWeight.w700,
          color: black || _lit(pitch) != null ? tokens.onAccent : tokens.text,
        )
        .copyWith(fontFamilyFallback: const [Smufl.fontFamily], height: 1);
    final text = TextPainter(
      text: TextSpan(text: label, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    // A name never spills on the next key: it shrinks.
    final room = rect.width - 4;
    final scale = text.width > room ? room / text.width : 1.0;
    final bottom = rect.bottom - (compact ? 10 : (enlarged ? 24 : 18));
    canvas
      ..save()
      ..translate(
        rect.center.dx - text.width * scale / 2,
        bottom - text.height * scale,
      )
      ..scale(scale);
    text.paint(canvas, Offset.zero);
    canvas.restore();
    text.dispose();
  }

  @override
  SemanticsBuilderCallback? get semanticsBuilder {
    final nameOf = this.nameOf;
    if (nameOf == null) return null;
    return (size) => [
      for (var pitch = layout.lowPitch; pitch <= layout.highPitch; pitch++)
        CustomPainterSemantics(
          rect: Rect.fromLTRB(
            layout.keyRect(pitch).left,
            0,
            layout.keyRect(pitch).left + layout.keyRect(pitch).width,
            PianoLayout.isBlack(pitch)
                ? size.height * _blackHeight
                : size.height,
          ),
          properties: SemanticsProperties(
            label: nameOf(pitch),
            button: true,
            selected: selected.contains(pitch) || correct.contains(pitch),
            textDirection: TextDirection.ltr,
            onTap: onKey == null ? null : () => onKey!(pitch),
          ),
        ),
    ];
  }

  @override
  bool shouldRepaint(LessonKeyboardPainter old) =>
      old.tokens != tokens ||
      old.palette != palette ||
      old.compact != compact ||
      old.enlarged != enlarged ||
      old.pulse != pulse ||
      old.layout.width != layout.width ||
      old.layout.lowPitch != layout.lowPitch ||
      old.layout.highPitch != layout.highPitch ||
      !setEquals(old.hinted, hinted) ||
      !setEquals(old.selected, selected) ||
      !setEquals(old.correct, correct) ||
      !setEquals(old.wrong, wrong) ||
      !mapEquals(old.labels, labels);
}
