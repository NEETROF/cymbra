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

import '../notation/ornament_copy.dart';
import '../painters/mini_keyboard_painter.dart';
import '../painters/ornament_sign.dart';
import '../painters/smufl.dart';
import '../state/note_ornament.dart';
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import '../theme/play_palette.dart';
import 'buttons.dart';

/// One ornament explained: its sign and its name, the notes to play in words and
/// on a keyboard.
///
/// Drawings: `Refonte-ornement-signe-*`, `Refonte-ornement-nouveau-*`.
class OrnamentExplanation extends StatelessWidget {
  const OrnamentExplanation({
    super.key,
    required this.ornament,
    required this.copy,
    required this.nameOf,
    this.trailing,
  });

  final NoteOrnament ornament;
  final OrnamentCopy copy;
  final String Function(OrnamentNote note) nameOf;

  /// At the end of the line of the name.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final tokens = context.tokens;
    final words = copy.text.split('*');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            ExcludeSemantics(
              child: CustomPaint(
                size: compact ? const Size(38, 34) : const Size(56, 54),
                painter: _SignPainter(
                  kind: ornament.kind,
                  space: compact ? 10.5 : 15.5,
                  baseline: compact ? 26 : 42,
                  color: tokens.text,
                ),
              ),
            ),
            SizedBox(width: compact ? 10 : 14),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  copy.name,
                  style: context.type.title(
                    compact ? TitleSize.s22 : TitleSize.s30,
                  ),
                ),
              ),
            ),
            ?trailing,
          ],
        ),
        SizedBox(height: compact ? 6 : 14),
        Text.rich(
          TextSpan(
            children: [
              // Between two stars, what stands out.
              for (final (i, part) in words.indexed)
                TextSpan(text: part, style: i.isOdd ? emphasis() : null),
            ],
          ),
          style: context.type.text(
            compact ? TextSize.s15 : TextSize.s19,
            height: 1.42,
          ),
        ),
        SizedBox(height: compact ? 11 : 21),
        Semantics(
          image: true,
          label: copy.keys,
          child: SizedBox(
            height: compact ? 72 : 120,
            child: CustomPaint(
              painter: MiniKeyboardPainter.around(
                keys: _keys(),
                textSize: compact ? 13 : 19,
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// The written note in the colour of its hand, its neighbours in the pale one.
  /// Always the light colours: a keyboard is the same in both themes.
  List<ShownKey> _keys() {
    final palette = PlayPalette.fromTokens(CymbraTokens.light);
    final left = ornament.leftHand;
    return [
      (
        pitch: ornament.note.pitch,
        color: left ? palette.leftHand : palette.rightHand,
        name: nameOf(ornament.note),
        nameColor: null,
      ),
      for (final note in ornament.neighbours)
        (
          pitch: note.pitch,
          color: left ? palette.optionalLeft : palette.optionalRight,
          name: nameOf(note),
          nameColor: palette.labelOnOptionalKey,
        ),
    ];
  }
}

class _SignPainter extends CustomPainter {
  const _SignPainter({
    required this.kind,
    required this.space,
    required this.baseline,
    required this.color,
  });

  final OrnamentKind kind;
  final double space;
  final double baseline;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => Smufl.draw(
    canvas,
    ornamentGlyph(kind),
    size.width / 2,
    baseline,
    space,
    color,
    centerX: true,
  );

  @override
  bool shouldRepaint(_SignPainter old) =>
      old.kind != kind || old.color != color || old.space != space;
}

/// The words around the explanations of the ornaments.
typedef OrnamentWords = ({
  /// That the written note is enough.
  String easier,
  String understood,
  String allSigns,
  String close,
});

/// The ornaments the player meets for the first time, one or two of them, before
/// the piece starts.
///
/// Drawings: `Refonte-ornement-nouveau-*`, `Refonte-ornement-nouveau-seul-*`.
class OrnamentWindow extends StatelessWidget {
  const OrnamentWindow({
    super.key,
    required this.title,
    required this.ornaments,
    required this.copyOf,
    required this.nameOf,
    required this.words,
    required this.onListen,
    required this.onUnderstood,
  });

  final String title;
  final List<NoteOrnament> ornaments;
  final OrnamentCopy Function(NoteOrnament ornament) copyOf;
  final String Function(OrnamentNote note) nameOf;
  final OrnamentWords words;
  final ValueChanged<NoteOrnament> onListen;
  final VoidCallback onUnderstood;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final single = ornaments.length == 1;
    final understood = SizedBox(
      height: MediaQuery.textScalerOf(context).scale(compact ? 46 : 58),
      width: single ? null : (compact ? 190 : 230),
      child: ButtonScale(
        size: compact ? ButtonSize.large : ButtonSize.form,
        child: FilledButton(
          key: const Key('ornament-understood'),
          onPressed: onUnderstood,
          child: Text(words.understood),
        ),
      ),
    );
    final easier = _Easier(words.easier, small: single);
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: switch ((compact, single)) {
          (true, true) => 420,
          (true, false) => 736,
          (false, true) => 500,
          (false, false) => 920,
        },
      ),
      child: Material(
        color: context.tokens.surface,
        borderRadius: BorderRadius.circular(context.metrics.dialog),
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          padding: compact
              ? EdgeInsets.fromLTRB(24, single ? 15.5 : 12.5, 24, 20)
              : EdgeInsets.fromLTRB(40, single ? 38.5 : 31, 40, 36),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: context.type.title(switch ((compact, single)) {
                    (true, true) => TitleSize.s21,
                    (_, true) || (true, _) => TitleSize.s25,
                    (false, false) => TitleSize.s36,
                  }),
                ),
              ),
              SizedBox(
                height: switch ((compact, single)) {
                  (true, true) => 9,
                  (true, false) => 6.5,
                  (false, true) => 30.5,
                  (false, false) => 23,
                },
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: compact ? 22 : 36,
                children: [
                  for (final ornament in ornaments)
                    Expanded(child: _lesson(context, ornament)),
                ],
              ),
              if (single) ...[
                SizedBox(height: compact ? 10 : 16),
                easier,
                SizedBox(height: compact ? 16 : 18),
                understood,
              ] else ...[
                SizedBox(height: compact ? 26 : 46),
                Row(
                  spacing: compact ? 30 : 20,
                  children: [
                    Expanded(child: easier),
                    understood,
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _lesson(BuildContext context, NoteOrnament ornament) {
    final compact = context.metrics.compact;
    final copy = copyOf(ornament);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OrnamentExplanation(ornament: ornament, copy: copy, nameOf: nameOf),
        SizedBox(height: compact ? 10 : 18),
        SizedBox(
          height: MediaQuery.textScalerOf(context).scale(compact ? 44 : 54),
          child: ButtonScale(
            size: ButtonSize.medium,
            child: ElevatedButton.icon(
              key: Key('ornament-listen-${ornament.kind.name}'),
              onPressed: () => onListen(ornament),
              icon: Icon(Icons.volume_up, size: compact ? 20 : 24),
              label: Text(copy.listen),
            ),
          ),
        ),
      ],
    );
  }
}

/// That the written note is enough, for whoever finds the ornament hard.
class _Easier extends StatelessWidget {
  const _Easier(this.text, {required this.small});

  final String text;
  final bool small;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: context.metrics.compact
        ? context.type.muted(small ? TextSize.s13 : TextSize.s14, height: 1.43)
        : context.type.muted(TextSize.s17, height: 1.44),
  );
}

/// Which side of its sign the bubble is on.
enum OrnamentBubbleSide { left, right, under }

/// The explanation of one ornament, beside its sign.
///
/// Drawings: `Refonte-ornement-signe-*`.
class OrnamentBubble extends StatelessWidget {
  const OrnamentBubble({
    super.key,
    required this.ornament,
    required this.copy,
    required this.nameOf,
    required this.words,
    required this.onListen,
    required this.onAllSigns,
    required this.onClose,
  });

  final NoteOrnament ornament;
  final OrnamentCopy copy;
  final String Function(OrnamentNote note) nameOf;
  final OrnamentWords words;
  final VoidCallback onListen;
  final VoidCallback onAllSigns;
  final VoidCallback onClose;

  static double widthOf(BuildContext context) =>
      context.metrics.compact ? 344 : 470;

  /// From the top of the bubble to the middle of its sign.
  static double signLineOf(BuildContext context) =>
      context.metrics.compact ? 29 : 46;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final tokens = context.tokens;
    final radius = BorderRadius.circular(compact ? 18 : 24);
    final margin = compact ? 16.0 : 24.0;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: const [
          BoxShadow(
            color: Color(0x660B0910),
            offset: Offset(0, 18),
            blurRadius: 44,
          ),
        ],
      ),
      child: Material(
        color: tokens.surface,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          padding: compact
              ? const EdgeInsets.fromLTRB(0, 10, 0, 12)
              : const EdgeInsets.fromLTRB(0, 20, 0, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                children: [
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: margin),
                    child: OrnamentExplanation(
                      ornament: ornament,
                      copy: copy,
                      nameOf: nameOf,
                      trailing: const SizedBox(width: 32),
                    ),
                  ),
                  Positioned(
                    right: compact ? 4 : 14,
                    top: compact ? -5 : 4,
                    child: IconButton(
                      key: const Key('notation-help-close'),
                      onPressed: onClose,
                      tooltip: words.close,
                      icon: Icon(
                        Icons.close,
                        size: 22,
                        color: tokens.mutedText,
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  margin,
                  compact ? 6 : 10,
                  margin,
                  compact ? 14 : 22,
                ),
                child: _Easier(words.easier, small: true),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: margin),
                child: ButtonScale(
                  size: compact ? ButtonSize.small : ButtonSize.medium,
                  child: Wrap(
                    spacing: 4,
                    children: [
                      FilledButton.icon(
                        key: const Key('ornament-listen'),
                        onPressed: onListen,
                        icon: Icon(Icons.volume_up, size: compact ? 21 : 25),
                        label: Text(copy.listen),
                      ),
                      TextButton(
                        key: const Key('ornament-all-signs'),
                        onPressed: onAllSigns,
                        child: Text(words.allSigns),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The ring around the sign that is explained, and the arrow of its bubble.
class OrnamentMarkPainter extends CustomPainter {
  const OrnamentMarkPainter({
    required this.sign,
    required this.radius,
    required this.ring,
    required this.bubble,
    required this.arrowX,
    required this.side,
  });

  /// The middle of the sign.
  final Offset sign;
  final double radius;
  final Color ring;
  final Color bubble;

  /// The edge of the bubble the arrow leans on, right or left of the sign.
  final double arrowX;
  final OrnamentBubbleSide side;

  /// Around a sign that leaves [ink].
  static double radiusOf(Rect ink, {required bool compact}) =>
      math.max(ink.width, ink.height) / 2 + (compact ? 7.5 : 11);

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..drawCircle(sign, radius, Paint()..color = ring.withValues(alpha: .12))
      ..drawCircle(
        sign,
        radius,
        Paint()
          ..color = ring
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    if (side == OrnamentBubbleSide.under) return;
    final tip = side == OrnamentBubbleSide.right ? -12.0 : 12.0;
    canvas.drawPath(
      Path()..addPolygon([
        Offset(arrowX + tip, sign.dy),
        Offset(arrowX - tip / 12, sign.dy - 12),
        Offset(arrowX - tip / 12, sign.dy + 12),
      ], true),
      Paint()..color = bubble,
    );
  }

  @override
  bool shouldRepaint(OrnamentMarkPainter old) =>
      old.sign != sign ||
      old.radius != radius ||
      old.ring != ring ||
      old.bubble != bubble ||
      old.arrowX != arrowX ||
      old.side != side;
}
