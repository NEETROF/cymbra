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

import 'cymbra_metrics.dart';
import 'cymbra_tokens.dart';
import 'cymbra_type.dart';
import 'play_palette.dart';

/// Sizes a button takes in the drawings. The theme uses [medium]; a
/// `ButtonScale` changes it for a subtree.
enum ButtonSize {
  /// On the row at the foot of a sheet (`Refonte-ouverture-portee-*`).
  strip(large: (52, TextSize.s16), phone: (40, TextSize.s14)),

  /// In a reminder (`Refonte-serie-rappel-*`).
  reminder(large: (44, TextSize.s17), phone: (32, TextSize.s14)),

  /// On the line of the title of a page (`Refonte-parcours-acquis-*`).
  title(large: (44, TextSize.s16), phone: (40, TextSize.s14)),
  small(large: (44, TextSize.s15), phone: (44, TextSize.s14)),
  medium(large: (52, TextSize.s17), phone: (44, TextSize.s15)),
  large(large: (56, TextSize.s18), phone: (48, TextSize.s16)),

  /// Under the fields of a form (`Refonte-connexion-email-*`).
  form(large: (58, TextSize.s18), phone: (52, TextSize.s17)),

  /// At the foot of a page that takes the whole window (`Refonte-micro-*`).
  page(large: (60, TextSize.s20), phone: (50, TextSize.s17)),

  /// Beside the [page] button: the other way on.
  pageOther(large: (60, TextSize.s18), phone: (50, TextSize.s16));

  const ButtonSize({
    required (double, TextSize) large,
    required (double, TextSize) phone,
  }) : _large = large,
       _phone = phone;

  final (double, TextSize) _large;
  final (double, TextSize) _phone;

  (double, TextSize) of(CymbraMetrics metrics) =>
      metrics.compact ? _phone : _large;
}

/// Shared shape of every button; only the two colours and the weight differ.
ButtonStyle cymbraButtonStyle(
  CymbraTokens tokens,
  CymbraMetrics metrics, {
  required ButtonSize size,
  required Color background,
  required Color foreground,
  FontWeight weight = FontWeight.w700,
  double? icon,
  double? side,
}) {
  final (height, text) = size.of(metrics);
  final label = CymbraType(tokens).text(text, weight: weight);
  return ButtonStyle(
    elevation: const WidgetStatePropertyAll(0),
    shadowColor: const WidgetStatePropertyAll(Colors.transparent),
    surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
    side: const WidgetStatePropertyAll(BorderSide.none),
    shape: const WidgetStatePropertyAll(StadiumBorder()),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    visualDensity: VisualDensity.standard,
    minimumSize: WidgetStatePropertyAll(Size(CymbraMetrics.touch, height)),
    padding: WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: side ?? (metrics.compact ? 16 : 24)),
    ),
    iconSize: WidgetStatePropertyAll(icon ?? 22),
    textStyle: WidgetStatePropertyAll(label),
    backgroundColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.disabled) && background.a > 0
          ? tokens.raised
          : background,
    ),
    foregroundColor: _enabledOr(foreground, tokens.mutedText),
    iconColor: _enabledOr(foreground, tokens.mutedText),
    overlayColor: WidgetStatePropertyAll(foreground.withValues(alpha: .1)),
  );
}

WidgetStateProperty<Color> _enabledOr(Color enabled, Color disabled) =>
    WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.disabled) ? disabled : enabled,
    );

/// [base] with its buttons at [size].
///
/// The four looks of the drawings are Flutter's own widgets: [FilledButton] is
/// the main action, [ElevatedButton] the secondary one on a soft accent,
/// [OutlinedButton] the neutral one, [TextButton] the quiet one. None has an
/// outline or an elevation.
ThemeData withButtonSize(
  ThemeData base,
  CymbraTokens tokens,
  CymbraMetrics metrics,
  ButtonSize size, {
  double? side,
}) {
  ButtonStyle style(Color background, Color foreground, [FontWeight? weight]) =>
      cymbraButtonStyle(
        tokens,
        metrics,
        size: size,
        background: background,
        foreground: foreground,
        weight: weight ?? FontWeight.w700,
        side: side,
      );
  return base.copyWith(
    filledButtonTheme: FilledButtonThemeData(
      style: cymbraButtonStyle(
        tokens,
        metrics,
        size: size,
        background: tokens.accent,
        foreground: tokens.onAccent,
        icon: size.of(metrics).$2.size + 8,
        side: side,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: style(tokens.accentSoft, tokens.accent),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: style(tokens.raised, tokens.text, FontWeight.w600),
    ),
    textButtonTheme: TextButtonThemeData(
      style: style(Colors.transparent, tokens.accent),
    ),
  );
}

/// The Material theme of the redesign for one set of [tokens].
///
/// A standard widget that reaches the drawing through this theme is used as it
/// is (spec: "The theme comes before a new component").
ThemeData buildAppTheme(CymbraTokens tokens, CymbraMetrics metrics) {
  final type = CymbraType(tokens);
  final scheme =
      ColorScheme.fromSeed(
        seedColor: tokens.accent,
        brightness: tokens.brightness,
      ).copyWith(
        surface: tokens.surface,
        onSurface: tokens.text,
        onSurfaceVariant: tokens.mutedText,
        surfaceContainerHighest: tokens.raised,
        primary: tokens.accent,
        onPrimary: tokens.onAccent,
        secondary: tokens.accent,
        onSecondary: tokens.onAccent,
        tertiary: tokens.success,
        error: tokens.error,
        onError: tokens.onError,
        outline: tokens.mutedText,
        outlineVariant: tokens.line,
        surfaceTint: Colors.transparent,
      );
  RoundedRectangleBorder rounded(double radius) =>
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius));
  final body = type.text(metrics.compact ? TextSize.s14 : TextSize.s16);
  final base = ThemeData(
    useMaterial3: true,
    brightness: tokens.brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: tokens.background,
    fontFamily: kTextFamily,
  );
  final themed = base.copyWith(
    extensions: [tokens, PlayPalette.fromTokens(tokens)],
    textTheme: base.textTheme
        .apply(bodyColor: tokens.text, displayColor: tokens.text)
        .copyWith(bodyMedium: body),
    iconTheme: IconThemeData(color: tokens.text, size: 24),
    dividerTheme: DividerThemeData(color: tokens.line, thickness: 1, space: 1),
    cardTheme: CardThemeData(
      color: tokens.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: rounded(metrics.card),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: tokens.surface,
      barrierColor: tokens.scrim,
      elevation: 0,
      shape: rounded(metrics.dialog),
      insetPadding: const EdgeInsets.all(Gaps.lg),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: tokens.accent,
      linearTrackColor: tokens.track,
    ),
    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(
          Size.square(CymbraMetrics.touch),
        ),
        foregroundColor: _enabledOr(tokens.text, tokens.mutedText),
      ),
    ),
    switchTheme: SwitchThemeData(
      trackColor: _selected(tokens.accent, tokens.raised),
      thumbColor: _selected(tokens.onAccent, tokens.mutedText),
      trackOutlineColor: _selected(tokens.accent, tokens.mutedText),
    ),
    sliderTheme: SliderThemeData(
      trackHeight: 6,
      padding: EdgeInsets.zero,
      activeTrackColor: tokens.accent,
      inactiveTrackColor: tokens.raised,
      thumbColor: tokens.accent,
      overlayColor: tokens.accent.withValues(alpha: .1),
      thumbShape: _RingedThumb(
        radius: metrics.compact ? 10 : 12,
        ring: tokens.surface,
      ),
      trackShape: const RoundedRectSliderTrackShape(),
      tickMarkShape: SliderTickMarkShape.noTickMark,
      showValueIndicator: ShowValueIndicator.never,
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: tokens.text,
      unselectedLabelColor: tokens.mutedText,
      labelStyle: type.title(
        metrics.compact ? TitleSize.s15 : TitleSize.s24,
        weight: FontWeight.w700,
      ),
      unselectedLabelStyle: type.title(
        metrics.compact ? TitleSize.s15 : TitleSize.s24,
        weight: FontWeight.w700,
      ),
      indicator: UnderlineTabIndicator(
        borderRadius: BorderRadius.circular(2),
        borderSide: BorderSide(
          color: tokens.accent,
          width: metrics.compact ? 2 : 3,
        ),
      ),
      indicatorSize: TabBarIndicatorSize.label,
      dividerColor: Colors.transparent,
    ),
  );
  return withButtonSize(themed, tokens, metrics, ButtonSize.medium);
}

WidgetStateProperty<Color> _selected(Color on, Color off) =>
    WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.selected) ? on : off,
    );

/// A round thumb that a ring of the surface colour sets apart from the track.
/// It stays inside the track at both ends.
class _RingedThumb extends SliderComponentShape {
  const _RingedThumb({required this.radius, required this.ring});

  final double radius;
  final Color ring;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) =>
      Size.fromRadius(radius);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    // `center` is in the canvas's coordinates: the value gives the left edge.
    final width = parentBox.size.width;
    final fraction = textDirection == TextDirection.rtl ? 1 - value : value;
    // Flutter keeps the first and last steps off the ends by half the track.
    final inset = isDiscrete ? sliderTheme.trackHeight! / 2 : 0.0;
    final start = center.dx - inset - fraction * (width - 2 * inset);
    final at = Offset(
      center.dx.clamp(start + radius, start + width - radius),
      center.dy,
    );
    context.canvas
      ..drawCircle(at, radius + 4, Paint()..color = ring)
      ..drawCircle(at, radius, Paint()..color = sliderTheme.thumbColor!);
  }
}
