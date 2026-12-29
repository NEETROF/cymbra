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

import 'package:flutter/painting.dart';

import '../theme/cymbra_theme.dart';
import '../theme/cymbra_tokens.dart';

/// User-selectable rendering theme of the notation views (Portée + Partition):
/// the app's dark surface, or a paper-like light background — engraved music
/// is sharpest dark-on-light (no halation on small dense glyphs), which is why
/// print scores are black on white.
enum NotationTheme { dark, paper }

/// The colour set a notation painter draws with. Each theme keeps the same
/// roles — per-hand note heads, correct green, accent cursor/wash — tuned for
/// contrast against its own background (the dark hand colours would drop to
/// 1.6–2.5:1 on paper, so paper carries darkened equivalents at ≥4.5:1).
class NotationPalette {
  final Color background;

  /// Glyph ink: clefs, stems, beams, signatures, flags.
  final Color ink;

  /// Staff/ledger lines, rests, lyrics and words — the quieter lane.
  final Color staffLine;

  /// Note heads by hand, and the satisfied ("correct") colour.
  final Color handRight;
  final Color handLeft;
  final Color correct;

  /// Playhead cursor and current-measure wash.
  final Color accent;

  /// The heads to play now, of either hand.
  final Color playing;

  /// Lerp target that *emphasises* a note head at the playhead: towards white
  /// on a dark background, towards black on paper (towards white would fade
  /// into the page).
  final Color emphasisTint;

  /// Wash behind the measures being practised.
  final Color practiceWash;

  /// Stems, flags and beams.
  final Color stem;

  /// Bar lines and brackets.
  final Color barLine;

  /// Ties and slurs.
  final Color slur;

  /// Measure numbers, rarer words.
  final Color number;

  /// The drawing of the redesign: a band under the music being played, a colour
  /// for the notes to play now, measure numbers. Off, the notation keeps its
  /// former look, for the screens that still have it.
  final bool crafted;

  /// Style of the measure numbers and of the other words around the music.
  final TextStyle words;

  const NotationPalette({
    required this.background,
    required this.ink,
    required this.staffLine,
    required this.handRight,
    required this.handLeft,
    required this.correct,
    required this.accent,
    required this.playing,
    required this.emphasisTint,
    required this.practiceWash,
    required this.stem,
    required this.barLine,
    required this.slur,
    required this.number,
    this.crafted = false,
    this.words = const TextStyle(),
  });

  static const dark = NotationPalette(
    background: CymbraColors.surfaceContainerLow,
    ink: CymbraColors.onSurface,
    staffLine: CymbraColors.onSurfaceVariant,
    handRight: CymbraColors.handRight,
    handLeft: CymbraColors.handLeft,
    correct: CymbraColors.tertiary,
    accent: CymbraColors.secondary,
    playing: CymbraColors.secondary,
    emphasisTint: Color(0xFFFFFFFF),
    practiceWash: Color(0x244EDEA3),
    stem: CymbraColors.onSurface,
    barLine: CymbraColors.onSurface,
    slur: CymbraColors.onSurface,
    number: CymbraColors.onSurfaceVariant,
  );

  static const paper = NotationPalette(
    background: Color(0xFFF7F4EC), // ivory
    ink: Color(0xFF1A1A1A), // 15.8:1 on ivory
    staffLine: Color(0xFF3A3A3A),
    handRight: Color(0xFF1D5FD6), // 5.2:1
    handLeft: Color(0xFFA85E00), // 4.5:1
    correct: Color(0xFF0D704A), // 5.6:1
    accent: Color(0xFF0B8577), // darkened teal for cursor/wash
    playing: Color(0xFF0B8577),
    emphasisTint: Color(0xFF000000),
    practiceWash: Color(0x244EDEA3),
    stem: Color(0xFF1A1A1A),
    barLine: Color(0xFF1A1A1A),
    slur: Color(0xFF1A1A1A),
    number: Color(0xFF3A3A3A),
  );

  static NotationPalette of(NotationTheme theme) => switch (theme) {
    NotationTheme.dark => dark,
    NotationTheme.paper => paper,
  };

  /// The redesigned notation, on the paper of [tokens] or on the dark surface
  /// chosen in the settings, which does not follow the theme of the app.
  static NotationPalette drawn(
    NotationTheme theme,
    CymbraTokens tokens, {
    TextStyle words = const TextStyle(),
  }) {
    final onPaper = theme == NotationTheme.paper;
    final sheet = onPaper ? tokens.onPaper : CymbraTokens.dark;
    return NotationPalette(
      background: onPaper ? tokens.paper : sheet.surface,
      ink: sheet.text,
      staffLine: onPaper ? CymbraTokens.staffLine : const Color(0xFF6B6378),
      handRight: sheet.rightHand,
      handLeft: sheet.leftHand,
      correct: sheet.success,
      accent: sheet.accent,
      playing: onPaper ? const Color(0xFFE6006E) : const Color(0xFFFF5FA2),
      emphasisTint: sheet.text,
      practiceWash: sheet.rightHand.withValues(alpha: 0.13),
      stem: onPaper ? const Color(0xFF4A4252) : const Color(0xFFCFC7DB),
      barLine: onPaper ? const Color(0xFF8D8478) : const Color(0xFF8B8399),
      slur: onPaper ? const Color(0xFF6B6272) : const Color(0xFFA79FB5),
      number: sheet.mutedText,
      crafted: true,
      words: words,
    );
  }
}
