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

TextStyle _titleStyle(BuildContext context) => context.metrics.compact
    ? context.type.text(TextSize.s13, weight: FontWeight.w600)
    : context.type.text(TextSize.s16, weight: FontWeight.w700);

/// One setting: its name, its control under it, then what it means.
///
/// The [hint] is left out on a phone, which has no room for it.
///
/// Drawings: `Refonte-reglages-jouer-*`, `Refonte-reglages-affichage-*`.
class SettingBlock extends StatelessWidget {
  const SettingBlock({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
    this.hint,
    this.notice,
    this.gap,
  });

  final String title;
  final Widget child;

  /// At the end of the line of the title.
  final Widget? trailing;
  final String? hint;

  /// The words of a [SettingNotice] under the control.
  final String? notice;

  /// Between the title and the control.
  final double? gap;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // On two lines when large texts do not fit on one.
        OverflowBar(
          alignment: MainAxisAlignment.spaceBetween,
          children: [
            Semantics(
              header: true,
              child: Text(title, style: _titleStyle(context)),
            ),
            ?trailing,
          ],
        ),
        SizedBox(height: gap ?? (compact ? 0 : 7)),
        child,
        if (notice case final notice?)
          Padding(
            padding: EdgeInsets.only(
              top: compact ? 2 : 10,
              bottom: compact ? 7 : 2,
            ),
            child: SettingNotice(notice),
          ),
        if (hint case final hint? when !compact)
          Padding(
            padding: const EdgeInsets.only(top: 7),
            child: Text(hint, style: context.type.muted(TextSize.s14)),
          ),
      ],
    );
  }
}

/// What the choice above it leads to.
///
/// Drawings: `Refonte-partiel-reglages-jouer-*`,
/// `Refonte-batterie-partiel-reglages-jouer-*`.
class SettingNotice extends StatelessWidget {
  const SettingNotice(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return Semantics(
      liveRegion: true,
      child: Container(
        constraints: BoxConstraints(minHeight: compact ? 46 : 64),
        alignment: AlignmentDirectional.centerStart,
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 12 : 16,
          vertical: compact ? 7 : 10,
        ),
        decoration: BoxDecoration(
          color: context.tokens.accentSoft,
          borderRadius: BorderRadius.circular(compact ? 12 : 14),
        ),
        child: Text(
          text,
          style: context.type.text(
            compact ? TextSize.s12 : TextSize.s15,
            weight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

/// A few values side by side, one of them current. Each part is as wide as its
/// word plus an equal share of the room left.
///
/// Drawings: `Refonte-reglages-jouer-*`, `Refonte-reglages-affichage-*`.
class SettingSegments<T> extends StatelessWidget {
  const SettingSegments({
    super.key,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
  });

  final List<T> values;
  final T selected;
  final String Function(T value) labelOf;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    TextStyle style(bool current) => context.type.text(
      compact ? TextSize.s12 : TextSize.s15,
      weight: FontWeight.w600,
      color: current ? tokens.onAccent : tokens.text,
    );
    final scaler = MediaQuery.textScalerOf(context);
    final wanted = [
      for (final value in values)
        (TextPainter(
              text: TextSpan(text: labelOf(value), style: style(false)),
              textDirection: Directionality.of(context),
              textScaler: scaler,
            )..layout()).width.ceilToDouble() +
            8,
    ];
    final total = wanted.fold(0.0, (sum, width) => sum + width);
    // The drawn box is lower than the tap area on a phone.
    return SizedBox(
      height: compact ? CymbraMetrics.touch : 48,
      child: Stack(
        children: [
          Positioned.fill(
            top: compact ? 4 : 0,
            bottom: compact ? 4 : 0,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: tokens.raised,
                borderRadius: BorderRadius.circular(compact ? 10 : 14),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: compact ? 3 : 4),
            child: LayoutBuilder(
              builder: (context, box) {
                final share = (box.maxWidth - total) / values.length;
                return Row(
                  children: [
                    for (final (index, value) in values.indexed)
                      SizedBox(
                        width: share >= 0
                            ? wanted[index] + share
                            : box.maxWidth * wanted[index] / total,
                        child: _segment(
                          context,
                          value,
                          style(value == selected),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _segment(BuildContext context, T value, TextStyle style) {
    final compact = context.metrics.compact;
    final current = value == selected;
    return Semantics(
      button: true,
      selected: current,
      inMutuallyExclusiveGroup: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onSelected(value),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: compact ? 7 : 4),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: current ? context.tokens.accent : null,
              borderRadius: BorderRadius.circular(compact ? 8 : 10),
            ),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(labelOf(value), maxLines: 1, style: style),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A value along a line, with its name and what it is worth above it.
///
/// It follows the finger and says so with [onChanged]; [onChangeEnd] is the
/// moment to apply something heavy.
///
/// Drawings: `Refonte-reglages-jouer-*` (speed), `Refonte-reglages-son-*`
/// (delay).
class SettingSlider extends StatelessWidget {
  const SettingSlider({
    super.key,
    required this.title,
    required this.valueText,
    this.detail,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
    this.onChangeEnd,
    required this.startLabel,
    required this.endLabel,
    this.mark,
    this.hint,
  });

  final String title;
  final String valueText;

  /// Before [valueText], in the quieter colour.
  final String? detail;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeEnd;

  /// Under both ends, except on a phone.
  final String startLabel;
  final String endLabel;

  /// A value worth finding again, such as the speed of the piece.
  final double? mark;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final muted = context.type.muted(TextSize.s13);
    final spoken = [valueText, ?detail].join(', ');
    return SettingBlock(
      title: title,
      hint: hint,
      gap: compact ? 0 : 7,
      trailing: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (detail case final detail?)
              Padding(
                padding: EdgeInsets.only(right: compact ? 10 : 14),
                child: Text(
                  detail,
                  style: context.type.muted(
                    compact ? TextSize.s13 : TextSize.s16,
                    weight: FontWeight.w500,
                  ),
                ),
              ),
            Text(valueText, style: _titleStyle(context)),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Transform.translate(
            offset: Offset(0, compact ? -4 : 0),
            child: SizedBox(
              height: CymbraMetrics.touch,
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackShape: _MarkedTrack(
                    mark == null ? null : (mark! - min) / (max - min),
                    context.tokens.mutedText,
                  ),
                ),
                child: Semantics(
                  label: title,
                  child: Slider(
                    value: value.clamp(min, max),
                    min: min,
                    max: max,
                    divisions: divisions,
                    semanticFormatterCallback: (_) => spoken,
                    onChanged: onChanged,
                    onChangeEnd: onChangeEnd,
                  ),
                ),
              ),
            ),
          ),
          if (!compact)
            Transform.translate(
              offset: const Offset(0, -5),
              child: ExcludeSemantics(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(startLabel, style: muted),
                    Text(endLabel, style: muted),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The line of a slider, with a stroke across it at [mark] (0 to 1).
class _MarkedTrack extends RoundedRectSliderTrackShape {
  const _MarkedTrack(this.mark, this.color);

  final double? mark;
  final Color color;

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required TextDirection textDirection,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isDiscrete = false,
    bool isEnabled = false,
    double additionalActiveTrackHeight = 0,
  }) {
    super.paint(
      context,
      offset,
      parentBox: parentBox,
      sliderTheme: sliderTheme,
      enableAnimation: enableAnimation,
      textDirection: textDirection,
      thumbCenter: thumbCenter,
      secondaryOffset: secondaryOffset,
      isDiscrete: isDiscrete,
      isEnabled: isEnabled,
      additionalActiveTrackHeight: additionalActiveTrackHeight,
    );
    final mark = this.mark;
    if (mark == null) return;
    final line = getPreferredRect(
      parentBox: parentBox,
      offset: offset,
      sliderTheme: sliderTheme,
      isEnabled: isEnabled,
      isDiscrete: isDiscrete,
    );
    final at = textDirection == TextDirection.rtl ? 1 - mark : mark;
    context.canvas.drawRect(
      Rect.fromCenter(
        center: Offset(line.left + line.width * at, line.center.dy),
        width: 2,
        height: 18,
      ),
      Paint()..color = color,
    );
  }
}

/// A setting that is on or off. The whole line switches it.
///
/// Drawings: `Refonte-reglages-son-*`, `Refonte-reglages-jouer-*`.
class SettingSwitch extends StatelessWidget {
  const SettingSwitch({
    super.key,
    required this.title,
    this.hint,
    required this.value,
    required this.onChanged,
  });

  final String title;

  /// Left out on a phone, unless the switch is off limits: it says why.
  final String? hint;
  final bool value;

  /// Null while the setting has no effect.
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final onChanged = this.onChanged;
    final title = Text(
      this.title,
      style: onChanged == null
          ? _titleStyle(context).copyWith(color: context.tokens.mutedText)
          : _titleStyle(context),
    );
    return MergeSemantics(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onChanged == null ? null : () => onChanged(!value),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: CymbraMetrics.touch),
          child: Row(
            spacing: Gaps.md,
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: compact ? 0 : 3,
                  children: [
                    title,
                    if (hint case final hint?
                        when !compact || onChanged == null)
                      Text(
                        hint,
                        style: context.type.muted(
                          compact ? TextSize.s12 : TextSize.s14,
                        ),
                      ),
                  ],
                ),
              ),
              Switch(
                value: value,
                onChanged: onChanged,
                padding: EdgeInsets.zero,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A line that says the current choice and opens the page of the others.
///
/// Drawings: `Refonte-reglages-son-*`, `Refonte-reglages-premiere-fois-*`.
class SettingRow extends StatelessWidget {
  const SettingRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.connected = false,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;

  /// Shows the dot of an instrument that is there. [value] says it in words.
  final bool connected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(compact ? 12 : 16),
    );
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: Material(
          color: tokens.raised,
          shape: shape,
          child: InkWell(
            customBorder: shape,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: compact ? 48 : 64),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 16),
                child: Row(
                  spacing: compact ? 10 : 14,
                  children: [
                    Icon(icon, size: compact ? 20 : 26, color: tokens.accent),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            label,
                            style: context.type.muted(
                              compact ? TextSize.s12 : TextSize.s14,
                            ),
                          ),
                          Text(
                            value,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _titleStyle(context),
                          ),
                        ],
                      ),
                    ),
                    if (connected)
                      SizedBox.square(
                        dimension: 9,
                        child: DecoratedBox(
                          decoration: ShapeDecoration(
                            color: tokens.success,
                            shape: const CircleBorder(),
                          ),
                        ),
                      ),
                    Icon(
                      Icons.chevron_right,
                      size: compact ? 18 : 22,
                      color: tokens.mutedText,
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
