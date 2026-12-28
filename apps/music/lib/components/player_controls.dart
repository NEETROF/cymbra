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
import 'text_height.dart';

/// Slower and faster around the speed, with the tempo it gives under it.
///
/// Drawings: `Refonte-lecteur-*`, `Refonte-passage-*`.
class SpeedStepper extends StatelessWidget {
  const SpeedStepper({
    super.key,
    required this.speedText,
    required this.bpm,
    required this.bpmLabel,
    required this.slowerLabel,
    required this.fasterLabel,
    required this.onSlower,
    required this.onFaster,
    this.beat,
    this.roomy = false,
  });

  final String speedText;
  final int bpm;

  /// The tempo in words, for a screen reader.
  final String bpmLabel;
  final String slowerLabel;
  final String fasterLabel;
  final VoidCallback? onSlower;
  final VoidCallback? onFaster;

  /// Strength of the beat being heard, 1 falling to 0: it lights the control.
  final Animation<double>? beat;

  /// Keeps the large sizes on a phone, where the bar around it is free.
  final bool roomy;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final small = context.metrics.compact && !roomy;
    final mark = context.type.muted(
      TextSize.s12,
      weight: FontWeight.w600,
      height: 14 / 12,
    );
    const figures = [FontFeature.tabularFigures()];
    Widget step(IconData icon, String label, VoidCallback? onTap) => Tooltip(
      message: label,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: small ? 36 : 42,
          height: CymbraMetrics.touch,
          child: Icon(
            icon,
            size: 20,
            color: onTap == null ? tokens.line : tokens.mutedText,
          ),
        ),
      ),
    );
    final content = Row(
      children: [
        step(Icons.remove, slowerLabel, onSlower),
        Expanded(
          child: MergeSemantics(
            // Larger text grows as far as the two buttons leave room.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    speedText,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.visible,
                    style: context.type
                        .text(
                          small ? TextSize.s14 : TextSize.s15,
                          weight: FontWeight.w700,
                          height: small ? 17 / 14 : 18 / 15,
                        )
                        .copyWith(fontFeatures: figures),
                  ),
                  Semantics(
                    label: bpmLabel,
                    excludeSemantics: true,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 3,
                      children: [
                        CustomPaint(
                          size: const Size(6.6, 12),
                          painter: QuarterNotePainter(tokens.mutedText),
                        ),
                        Text(
                          '= $bpm',
                          maxLines: 1,
                          style: mark.copyWith(fontFeatures: figures),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        step(Icons.add, fasterLabel, onFaster),
      ],
    );
    return SizedBox(
      width: switch ((context.metrics.compact, roomy)) {
        (true, false) => 118,
        (true, true) => 138,
        (false, false) => 132,
        (false, true) => 146,
      },
      height: CymbraMetrics.touch,
      child: switch (beat) {
        final beat? => AnimatedBuilder(
          animation: beat,
          builder: (context, child) => Material(
            color: Color.lerp(tokens.surface, tokens.accent, .45 * beat.value),
            shape: const StadiumBorder(),
            child: child,
          ),
          child: content,
        ),
        null => Material(
          color: tokens.surface,
          shape: const StadiumBorder(),
          child: content,
        ),
      },
    );
  }
}

/// A quarter note, before "= 72".
class QuarterNotePainter extends CustomPainter {
  const QuarterNotePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final unit = size.height / 12;
    canvas
      ..drawRect(Rect.fromLTWH(4.5 * unit, 0, unit, 9.6 * unit), paint)
      ..save()
      ..translate(2.7 * unit, 10 * unit)
      ..rotate(-math.pi / 9)
      ..drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: 5.2 * unit,
          height: 3.6 * unit,
        ),
        paint,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(QuarterNotePainter old) => old.color != color;
}

/// Starts and stops the piece.
///
/// Drawings: `Refonte-lecteur-*`.
class PlayPauseButton extends StatelessWidget {
  const PlayPauseButton({
    super.key,
    required this.playing,
    required this.label,
    required this.onTap,
  });

  final bool playing;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    return Tooltip(
      message: label,
      child: Material(
        color: tokens.accent,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(
            dimension: compact ? CymbraMetrics.touch : 52,
            child: Icon(
              playing ? Icons.pause : Icons.play_arrow,
              size: compact ? 26 : 30,
              color: tokens.onAccent,
            ),
          ),
        ),
      ),
    );
  }
}

/// A way of playing that is on or off, in the bar of the player. The word is
/// left out when there is no room for it.
///
/// Drawings: `Refonte-lecteur-*` ("M’attendre").
class BarToggle extends StatelessWidget {
  const BarToggle({
    super.key,
    required this.icon,
    required this.label,
    this.showLabel = true,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool showLabel;
  final bool value;
  final VoidCallback onTap;

  static const _labelPadding = EdgeInsets.fromLTRB(14, 0, 18, 0);
  static const double _iconSize = 20;

  /// How wide a button showing [label] is, at the text size the player asked
  /// for or with [scaler].
  static double widthOf(
    BuildContext context,
    String label, {
    TextScaler? scaler,
  }) =>
      _labelPadding.horizontal +
      _iconSize +
      Gaps.sm +
      textLineSize(context, label, _style(context), scaler: scaler).width;

  static TextStyle _style(BuildContext context) =>
      context.type.text(TextSize.s15, weight: FontWeight.w700);

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final color = value ? tokens.accent : tokens.mutedText;
    return Semantics(
      button: true,
      toggled: value,
      child: Tooltip(
        message: showLabel ? '' : label,
        child: Material(
          color: value ? tokens.accentSoft : tokens.surface,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              height: CymbraMetrics.touch,
              width: showLabel ? null : CymbraMetrics.touch,
              child: Padding(
                padding: showLabel ? _labelPadding : EdgeInsets.zero,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: Gaps.sm,
                  children: [
                    Icon(icon, size: _iconSize, color: color),
                    if (showLabel)
                      Text(
                        label,
                        maxLines: 1,
                        style: _style(context).copyWith(color: color),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The ways of reading the piece, one of them current, in equal parts. Icons
/// replace the words when there is no room for them.
///
/// Drawings: `Refonte-lecteur-*`, `Refonte-batterie-cascade-*`.
class ViewSwitch<T> extends StatelessWidget {
  const ViewSwitch({
    super.key,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.iconOf,
    this.iconsOnly = false,
    required this.onSelected,
  });

  final List<T> values;
  final T selected;
  final String Function(T value) labelOf;
  final IconData Function(T value) iconOf;
  final bool iconsOnly;
  final ValueChanged<T> onSelected;

  double get width => 8 + values.length * (iconsOnly ? 44 : 86);

  @override
  Widget build(BuildContext context) => Material(
    color: context.tokens.surface,
    shape: const StadiumBorder(),
    child: SizedBox(
      width: width,
      height: CymbraMetrics.touch,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          children: [
            for (final value in values) Expanded(child: _part(context, value)),
          ],
        ),
      ),
    ),
  );

  Widget _part(BuildContext context, T value) {
    final tokens = context.tokens;
    final current = value == selected;
    final color = current ? tokens.background : tokens.mutedText;
    return Semantics(
      button: true,
      selected: current,
      inMutuallyExclusiveGroup: true,
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () => onSelected(value),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: current ? tokens.text : null,
              shape: const StadiumBorder(),
            ),
            child: Center(
              child: iconsOnly
                  ? Tooltip(
                      message: labelOf(value),
                      child: Icon(iconOf(value), size: 20, color: color),
                    )
                  : Padding(
                      // Larger words fill the pill: they keep off its round ends.
                      padding: EdgeInsets.symmetric(
                        horizontal: isTextEnlarged(context) ? 9 : 4,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          labelOf(value),
                          maxLines: 1,
                          style: context.type.text(
                            TextSize.s14,
                            weight: FontWeight.w600,
                            color: color,
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The square of colour in front of what it stands for.
class _Swatch extends StatelessWidget {
  const _Swatch(this.color);

  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 11,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(3),
      ),
    ),
  );
}

/// What the colours of the notes stand for, where they cannot be turned off.
///
/// Drawings: `Refonte-batterie-cascade-*` (in a row),
/// `Refonte-batterie-grand-kit-*` (in a column).
class ColorLegend extends StatelessWidget {
  const ColorLegend({
    super.key,
    required this.entries,
    this.direction = Axis.horizontal,
    this.backing,
  });

  /// How far the [backing] reaches around the words.
  static const backingInsets = EdgeInsets.symmetric(
    horizontal: 10,
    vertical: 8,
  );

  final List<(Color, String)> entries;
  final Axis direction;

  /// Laid under the words where something passes behind them.
  final Color? backing;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final words = Flex(
      direction: direction,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: direction == Axis.vertical
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      spacing: direction == Axis.vertical ? 8 : (compact ? 12 : 16),
      children: [
        for (final (color, label) in entries)
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 7,
            children: [
              _Swatch(color),
              Text(
                label,
                maxLines: 1,
                style: context.type.text(
                  compact ? TextSize.s12 : TextSize.s14,
                  weight: FontWeight.w600,
                ),
              ),
            ],
          ),
      ],
    );
    final backing = this.backing;
    if (backing == null) return words;
    return DecoratedBox(
      decoration: ShapeDecoration(color: backing, shape: const StadiumBorder()),
      child: Padding(padding: backingInsets, child: words),
    );
  }
}

/// A kind of note, in its colour, that is shown or hidden.
///
/// Drawings: `Refonte-lecteur-*` ("Main gauche", "Main droite").
class ColorToggle extends StatelessWidget {
  const ColorToggle({
    super.key,
    required this.color,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final Color color;
  final String label;
  final bool value;

  /// Null while it only tells the colours apart: it then looks the same, but
  /// cannot be touched.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    return Semantics(
      button: true,
      enabled: onTap != null,
      toggled: value,
      child: Material(
        // It lies on the notes, which are on white in the light theme.
        color: switch (tokens.brightness) {
          _ when tokens.background == tokens.paper => tokens.accentSoft,
          Brightness.light => tokens.background,
          Brightness.dark => tokens.surface,
        },
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: compact ? 32 : 40,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 7,
                children: [
                  _Swatch(value ? color : tokens.line),
                  Text(
                    label,
                    maxLines: 1,
                    style: context.type.text(
                      compact ? TextSize.s12 : TextSize.s14,
                      weight: FontWeight.w600,
                      color: value ? tokens.text : tokens.mutedText,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A dot on the corner of an icon: its colour says the state behind it.
class StatusDot extends StatelessWidget {
  const StatusDot({
    super.key,
    required this.color,
    this.size = 13,
    this.ringed = true,
  });

  final Color color;
  final double size;

  /// Cut out of the picture it lies on. Not needed next to words.
  final bool ringed;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: ringed
            ? Border.all(color: context.tokens.background, width: 2)
            : null,
      ),
    ),
  );
}
