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

/// Semantic colours of the redesign (change: restyle-music-app, decision 1).
///
/// Read them from the context (`context.tokens.accent`), never from a static
/// constant: a static cannot follow a theme change. Values come from the
/// approved drawings (`design/music/generator/new.mjs`, `dark0` and `light`).
@immutable
class CymbraTokens extends ThemeExtension<CymbraTokens> {
  const CymbraTokens({
    required this.brightness,
    required this.background,
    required this.surface,
    required this.raised,
    required this.line,
    required this.text,
    required this.mutedText,
    required this.accent,
    required this.onAccent,
    required this.accentSoft,
    required this.rightHand,
    required this.leftHand,
    required this.rightScore,
    required this.leftScore,
    required this.wholeScore,
    required this.onScore,
    required this.onLeftScore,
    required this.success,
    required this.error,
    required this.onError,
    required this.scrim,
    required this.shadow,
    required this.paper,
    required this.track,
  });

  final Brightness brightness;

  /// The page, behind everything.
  final Color background;

  /// Cards, the rail, dialogs.
  final Color surface;

  /// What sits on a [surface]: tracks, inner tiles, neutral buttons.
  final Color raised;

  /// Separators and outlines of empty places. Decorative: never the only sign.
  final Color line;

  final Color text;
  final Color mutedText;

  /// The one colour to act.
  final Color accent;
  final Color onAccent;

  /// Translucent accent behind a secondary action or the current entry.
  final Color accentSoft;

  final Color rightHand;

  /// Left hand; also the warning colour of an offline or failed state.
  final Color leftHand;

  /// The scores of each way of playing, in the bars, the curves and the marks:
  /// brighter than the hands on the staves, and apart from each other.
  final Color rightScore;
  final Color leftScore;
  final Color wholeScore;

  /// The letters on [rightScore] and [wholeScore], then on [leftScore].
  final Color onScore;
  final Color onLeftScore;
  final Color success;
  final Color error;
  final Color onError;

  /// Veil behind a dialog.
  final Color scrim;
  final Color shadow;

  /// Sheet music and empty states. See [onPaper] for what is drawn on it.
  final Color paper;

  /// Unfilled part of a progress bar.
  final Color track;

  static const dark = CymbraTokens(
    brightness: Brightness.dark,
    background: Color(0xFF15121B),
    surface: Color(0xFF1F1B28),
    raised: Color(0xFF2C2738),
    line: Color(0xFF3D364C),
    text: Color(0xFFF5F0E6),
    mutedText: Color(0xFFB8AFC2),
    accent: Color(0xFFC6ABFF),
    onAccent: Color(0xFF1D1230),
    accentSoft: Color(0x24C6ABFF),
    rightHand: Color(0xFF7FB2FF),
    leftHand: Color(0xFFFFB454),
    rightScore: Color(0xFF4D9BFF),
    leftScore: Color(0xFFFFC247),
    wholeScore: Color(0xFFFF5CA8),
    onScore: Color(0xFF15121B),
    onLeftScore: Color(0xFF15121B),
    success: Color(0xFF79E2B0),
    error: Color(0xFFFF8A80),
    onError: Color(0xFF2B0907),
    scrim: Color(0xC70B0910),
    shadow: Color(0x990B0910),
    paper: Color(0xFFF7F1E3),
    track: Color(0xFF2C2738),
  );

  static const light = CymbraTokens(
    brightness: Brightness.light,
    background: Color(0xFFE8E4EE),
    surface: Color(0xFFFAF9FC),
    raised: Color(0xFFDDD6E8),
    line: Color(0xFFC9C0D6),
    text: Color(0xFF1D1726),
    mutedText: Color(0xFF5D5369),
    accent: Color(0xFF5B2BC4),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0x1C5B2BC4),
    rightHand: Color(0xFF1D5FD6),
    leftHand: Color(0xFFA85E00),
    rightScore: Color(0xFF1F6BFF),
    leftScore: Color(0xFFDB7500),
    wholeScore: Color(0xFFD4148C),
    onScore: Color(0xFFFFFFFF),
    onLeftScore: Color(0xFF15121B),
    success: Color(0xFF0D704A),
    error: Color(0xFFB4232F),
    onError: Color(0xFFFFFFFF),
    scrim: Color(0x991D1726),
    shadow: Color(0x990B0910),
    paper: Color(0xFFFFFBF0),
    track: Color(0xFFDDD6E8),
  );

  /// The same roles for what is drawn on [paper], identical in both themes but
  /// for the paper itself. `PaperSurface` installs them for its subtree.
  CymbraTokens get onPaper => CymbraTokens(
    brightness: Brightness.light,
    background: paper,
    surface: paper,
    raised: const Color(0xFFEADFC9),
    line: const Color(0xFFD8CCB4),
    text: const Color(0xFF221C2B),
    mutedText: const Color(0xFF655C6B),
    accent: const Color(0xFF4B1FB0),
    onAccent: const Color(0xFFFFFFFF),
    accentSoft: const Color(0x1A4B1FB0),
    rightHand: light.rightHand,
    leftHand: light.leftHand,
    rightScore: light.rightScore,
    // A little darker, to stand out as much there.
    leftScore: const Color(0xFFC96A00),
    wholeScore: light.wholeScore,
    onScore: light.onScore,
    onLeftScore: light.onLeftScore,
    success: light.success,
    error: light.error,
    onError: light.onError,
    scrim: scrim,
    shadow: shadow,
    paper: paper,
    track: const Color(0xFFD8CCB4),
  );

  /// Staff lines on [paper], quieter than the notes.
  static const staffLine = Color(0xFFB9AE9C);

  /// Bar lines on [paper], and the dashes of an area where a file can be dropped.
  static const staffBar = Color(0xFF8D8478);

  static CymbraTokens of(BuildContext context) =>
      Theme.of(context).extension<CymbraTokens>() ?? dark;

  @override
  CymbraTokens copyWith() => this;

  /// Themes switch at once (spec: "SHALL apply at once"), so there is no blend.
  @override
  CymbraTokens lerp(CymbraTokens? other, double t) =>
      t < 0.5 || other == null ? this : other;
}

/// Colours of the Discord brand. They do not follow the theme.
abstract final class DiscordColors {
  static const background = Color(0xFF5865F2);
  static const foreground = Color(0xFFFFFFFF);
}

extension CymbraTokensContext on BuildContext {
  CymbraTokens get tokens => CymbraTokens.of(this);
}
