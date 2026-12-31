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

import 'cymbra_theme.dart';
import 'cymbra_tokens.dart';
import 'picture_colors.dart';

/// Colours of the play surfaces: keyboard, cascade, drums, hit effects.
///
/// A painter has no context, so it takes this as a parameter and repaints when
/// it changes; the widget reads it with [PlayPalette.of]. Sheet music has its
/// own palette, because its paper / dark setting is separate from the theme.
@immutable
class PlayPalette extends ThemeExtension<PlayPalette> {
  const PlayPalette({
    required this.background,
    required this.panel,
    required this.pad,
    required this.edge,
    required this.boundary,
    required this.text,
    required this.accent,
    required this.pressed,
    required this.effect,
    required this.rightHand,
    required this.leftHand,
    required this.correct,
    required this.error,
    required this.highlight,
    required this.whiteKey,
    required this.whiteKeyEdge,
    required this.blackKey,
    required this.octaveLabel,
    required this.labelOnLitKey,
    required this.optionalRight,
    required this.optionalLeft,
    required this.labelOnOptionalKey,
    required this.keyBed,
    required this.felt,
    required this.farKey,
    required this.blackLane,
    required this.playingOutline,
    required this.ground,
    required this.mutedText,
    required this.lane,
    required this.road,
    required this.cymbal,
    required this.cymbalEdge,
    required this.cymbalMark,
    required this.cymbalShade,
    required this.handShade,
    required this.kick,
    required this.kickShade,
  });

  /// Behind the falling notes.
  final Color background;

  /// Behind the pad strip, and an idle pad.
  final Color panel;
  final Color pad;

  /// Quiet outlines, such as the hit line's.
  final Color edge;

  /// Dashed end of the chosen keyboard size.
  final Color boundary;
  final Color text;

  /// Hit line and struck pads.
  final Color accent;

  /// A key held that the score does not ask for.
  final Color pressed;

  /// Neutral hits and the pieces Wait Mode expects.
  final Color effect;
  final Color rightHand;
  final Color leftHand;
  final Color correct;
  final Color error;

  /// What an event brightens towards, and the beat rules.
  final Color highlight;
  final Color whiteKey;
  final Color whiteKeyEdge;
  final Color blackKey;
  final Color octaveLabel;

  /// Note name on a key lit in a hand colour.
  final Color labelOnLitKey;

  /// A key the player may press and never has to, such as the second note of a
  /// trill, and its name.
  final Color optionalRight;
  final Color optionalLeft;
  final Color labelOnOptionalKey;

  /// Between the keys, and the strip of felt above them.
  final Color keyBed;
  final Color felt;

  /// A white key the piece does not use.
  final Color farKey;

  /// Behind the falling notes, above a black key.
  final Color blackLane;

  /// Around the note to play now where a brighter tint would not show; null
  /// where it does.
  final Color? playingOutline;

  /// The screen around the play surface, under the drum kit.
  final Color ground;
  final Color mutedText;

  /// Drum lanes, and the stage's road from the far end to the kit.
  final Color lane;
  final List<Color> road;

  /// A stroke on a cymbal: its body, the outline of an open one, the cross on
  /// it, and its side on the stage. A stroke on a drum is [rightHand].
  final Color cymbal;
  final Color cymbalEdge;
  final Color cymbalMark;
  final Color cymbalShade;
  final Color handShade;

  /// The feet.
  final Color kick;
  final Color kickShade;

  /// Look of the app before the redesign, still used by the player.
  static const former = PlayPalette(
    background: CymbraColors.background,
    panel: CymbraColors.surfaceContainerLow,
    pad: CymbraColors.surfaceContainerHigh,
    edge: CymbraColors.outlineVariant,
    boundary: CymbraColors.outline,
    text: CymbraColors.onSurface,
    accent: CymbraColors.primary,
    pressed: CymbraColors.primaryContainer,
    effect: CymbraColors.secondary,
    rightHand: CymbraColors.handRight,
    leftHand: CymbraColors.handLeft,
    correct: CymbraColors.tertiary,
    error: CymbraColors.error,
    highlight: Color(0xFFFFFFFF),
    whiteKey: CymbraColors.pianoWhite,
    whiteKeyEdge: Color(0xFFE2E8F0),
    blackKey: CymbraColors.pianoBlack,
    octaveLabel: Color(0xFF64748B),
    labelOnLitKey: CymbraColors.surfaceContainerLowest,
    optionalRight: Color(0xFFD3E1FA),
    optionalLeft: Color(0xFFFFE5C3),
    labelOnOptionalKey: CymbraColors.surfaceContainerLowest,
    keyBed: CymbraColors.background,
    felt: CymbraColors.background,
    farKey: CymbraColors.pianoWhite,
    blackLane: Color(0x33000000),
    playingOutline: null,
    ground: CymbraColors.background,
    mutedText: CymbraColors.onSurface,
    lane: CymbraColors.surfaceContainerLow,
    road: [CymbraColors.background, CymbraColors.surfaceContainerHigh],
    cymbal: Color(0xFFBDD6FF),
    cymbalEdge: Color(0xFFBDD6FF),
    cymbalMark: CymbraColors.surfaceContainerLowest,
    cymbalShade: Color(0xFF5E86C4),
    handShade: Color(0xFF3E6DB5),
    kick: Color(0xFFFFA742),
    kickShade: Color(0xFFB26F18),
  );

  /// The redesign: in the drawings the hands play in the right-hand blue and
  /// the feet in the left-hand amber, whatever the piece of the kit.
  factory PlayPalette.fromTokens(CymbraTokens tokens) {
    final light = tokens.brightness == Brightness.light;
    // Light falling notes stand on a white zone, so that they are the darkest
    // thing in it (drawings of the light player).
    final zone = light ? const Color(0xFFFFFFFF) : tokens.background;
    return PlayPalette(
      background: zone,
      panel: tokens.surface,
      pad: tokens.raised,
      edge: tokens.line,
      boundary: tokens.mutedText,
      text: tokens.text,
      accent: tokens.accent,
      // One pink in both themes: the accent is too close to the right-hand blue.
      pressed: const Color(0xFFFF5FA2),
      effect: tokens.accent,
      rightHand: tokens.rightHand,
      leftHand: tokens.leftHand,
      correct: tokens.success,
      error: tokens.error,
      highlight: light ? tokens.text : const Color(0xFFFFFFFF),
      whiteKey: const Color(0xFFF1EADB),
      whiteKeyEdge: const Color(0xFFD8D1C4),
      blackKey: tokens.onPaper.text,
      octaveLabel: tokens.onPaper.mutedText,
      labelOnLitKey: light ? const Color(0xFFFFFFFF) : tokens.onAccent,
      optionalRight: light ? const Color(0xFFB9D0F7) : const Color(0xFFD3E1FA),
      optionalLeft: Color.lerp(
        const Color(0xFFFFFFFF),
        tokens.leftHand,
        light ? .3 : .35,
      )!,
      labelOnOptionalKey: CymbraTokens.light.text,
      keyBed: light ? const Color(0xFF8F8599) : tokens.background,
      felt: PictureColors.lacquer,
      farKey: const Color(0xFFCFC7B8),
      blackLane: light ? const Color(0xFFF1EDF6) : const Color(0x33000000),
      playingOutline: light ? tokens.onPaper.text : null,
      ground: tokens.background,
      mutedText: tokens.mutedText,
      lane: light
          ? const Color(0xFFF1EDF6)
          : Color.lerp(zone, tokens.surface, 0.75)!,
      road: [Color.lerp(zone, tokens.surface, 0.2)!, tokens.raised],
      cymbal: light ? const Color(0xFF4480E6) : const Color(0xFFBDD6FF),
      cymbalEdge: light ? tokens.rightHand : const Color(0xFFBDD6FF),
      cymbalMark: light ? const Color(0xFFFFFFFF) : tokens.onAccent,
      cymbalShade: light ? const Color(0xFF1F52AE) : const Color(0xFF5E86C4),
      handShade: light ? const Color(0xFF12408F) : const Color(0xFF3E6DB5),
      kick: tokens.leftHand,
      kickShade: const Color(0xFFB26F18),
    );
  }

  static PlayPalette of(BuildContext context) =>
      Theme.of(context).extension<PlayPalette>() ?? former;

  @override
  PlayPalette copyWith() => this;

  @override
  PlayPalette lerp(PlayPalette? other, double t) =>
      t < 0.5 || other == null ? this : other;
}
