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

import 'cymbra_tokens.dart';

/// Families of the redesign: titles and large figures, then everything else.
const String kTitleFamily = 'Bricolage Grotesque';
const String kTextFamily = 'Instrument Sans';

/// Sizes of the drawings for titles, in logical pixels, with the letter
/// spacing most used at that size. A drawing's `font-size` names its entry.
enum TitleSize {
  s13(13, 0),
  s14(14, -.2),
  s15(15, 0),
  s16(16, -.3),
  s17(17, 0),
  s18(18, -.3),
  s19(19, -.3),
  s20(20, -.3),
  s21(21, -.4),
  s22(22, -.4),
  s23(23, -.4),
  s24(24, -.5),
  s25(25, -.6),
  s26(26, -.6),
  s27(27, -.4),
  s28(28, -.6),
  s30(30, -.8),
  s32(32, -.8),
  s34(34, -1),
  s36(36, -1),
  s38(38, -1.1),
  s40(40, -1.2),
  s42(42, -1.2),
  s44(44, -.8),
  s46(46, -1),
  s50(50, -.4),
  s52(52, -1.8),
  s54(54, -2.6),
  s56(56, -2),
  s58(58, -1.8),
  s60(60, -2.2),
  s64(64, -2.4),
  s68(68, -2.2),
  s72(72, -2.5),
  s76(76, 0),
  s80(80, -2.8),
  s96(96, -4),
  s120(120, -4),
  s150(150, -6),
  s200(200, -9),
  s240(240, -4);

  const TitleSize(this.size, this.letterSpacing);
  final double size;
  final double letterSpacing;
}

/// Sizes of the drawings for text and controls.
enum TextSize {
  /// Labels of the phone rail and letters of a `WayMark` only; every other text
  /// is 12 or more.
  s11(11),
  s12(12),
  s13(13),
  s14(14),
  s15(15),
  s16(16),
  s17(17),
  s18(18),
  s19(19),
  s20(20),
  s24(24);

  const TextSize(this.size);
  final double size;
}

/// Text styles built from the tokens in force: `context.type.text(...)`.
///
/// Both families are variable fonts, so the axes are set along with the
/// weight: `wght` always, and `opsz` for the titles, as a browser does for the
/// drawings.
@immutable
class CymbraType {
  const CymbraType(this._tokens);
  final CymbraTokens _tokens;

  TextStyle title(
    TitleSize size, {
    FontWeight weight = FontWeight.w800,
    Color? color,
    double height = 1.4,
  }) => TextStyle(
    fontFamily: kTitleFamily,
    fontSize: size.size,
    height: height,
    letterSpacing: size.letterSpacing,
    fontWeight: weight,
    fontVariations: [
      FontVariation.weight(weight.value.toDouble()),
      FontVariation.opticalSize(size.size.clamp(12, 96)),
    ],
    color: color ?? _tokens.text,
  );

  /// A sentence of a lesson, in the letters of a title but a little looser.
  ///
  /// Drawings: `Refonte-lecon-*`.
  TextStyle lessonPrompt(TitleSize size, {Color? color}) => title(
    size,
    weight: FontWeight.w700,
    height: 1.32,
    color: color,
  ).copyWith(letterSpacing: -.4);

  TextStyle text(
    TextSize size, {
    FontWeight weight = FontWeight.w400,
    Color? color,
    double height = 1.4,
  }) => TextStyle(
    fontFamily: kTextFamily,
    fontSize: size.size,
    height: height,
    letterSpacing: 0,
    fontWeight: weight,
    fontVariations: [FontVariation.weight(weight.value.toDouble())],
    color: color ?? _tokens.text,
  );

  /// [text] in the quieter colour.
  TextStyle muted(
    TextSize size, {
    FontWeight weight = FontWeight.w400,
    double height = 1.4,
  }) => text(size, weight: weight, color: _tokens.mutedText, height: height);
}

/// What makes a few words of a paragraph stand out: only the weight and, if
/// given, the colour; the size stays that of the paragraph.
TextStyle emphasis({FontWeight weight = FontWeight.w700, Color? color}) =>
    TextStyle(
      fontWeight: weight,
      fontVariations: [FontVariation.weight(weight.value.toDouble())],
      color: color,
    );

extension CymbraTypeContext on BuildContext {
  CymbraType get type => CymbraType(tokens);
}
