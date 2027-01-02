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
import 'package:flutter_test/flutter_test.dart';
import 'package:music/theme/cymbra_tokens.dart';
import 'package:music/theme/play_palette.dart';

/// Contrast of every pair of tokens in use (spec: "Both themes stay legible"):
/// 4.5:1 for a text, 3:1 for a control or a hand colour.
double contrast(Color a, Color b) {
  final (la, lb) = (a.computeLuminance(), b.computeLuminance());
  return (math.max(la, lb) + .05) / (math.min(la, lb) + .05);
}

typedef Pair = (String name, Color front, Color back);

/// What is written on each background, by the theme and the components.
List<Pair> textPairs(CymbraTokens t) => [
  for (final (name, back) in [
    ('background', t.background),
    ('surface', t.surface),
    ('raised', t.raised),
  ]) ...[
    ('text on $name', t.text, back),
    ('muted text on $name', t.mutedText, back),
  ],
  for (final (name, back) in [
    ('background', t.background),
    ('surface', t.surface),
  ]) ...[
    ('accent on $name', t.accent, back),
    (
      'accent on its soft tint over $name',
      t.accent,
      Color.alphaBlend(t.accentSoft, back),
    ),
    ('success on $name', t.success, back),
    ('error on $name', t.error, back),
    ('selected segment or filter on $name', back, t.text),
  ],
  ('label on accent', t.onAccent, t.accent),
  ('label on error', t.onError, t.error),
  ('letters of the right hand', t.onScore, t.rightScore),
  ('letters of the left hand', t.onLeftScore, t.leftScore),
  ('letters of both hands', t.onScore, t.wholeScore),
];

List<Pair> controlPairs(CymbraTokens t) => [
  for (final (name, back) in [
    ('background', t.background),
    ('surface', t.surface),
  ]) ...[
    ('right hand on $name', t.rightHand, back),
    ('left hand on $name', t.leftHand, back),
    ('main button on $name', t.accent, back),
  ],
  ('score of the right hand', t.rightScore, t.surface),
  ('score of the left hand', t.leftScore, t.surface),
  ('score of both hands', t.wholeScore, t.surface),
  ('success icon on raised', t.success, t.raised),
  ('warning icon on raised', t.leftHand, t.raised),
  ('progress on its track', t.accent, t.track),
  ('success progress on its track', t.success, t.track),
  ('switch outline on surface', t.mutedText, t.surface),
  ('switch thumb on accent', t.onAccent, t.accent),
];

List<Pair> playPairs(PlayPalette p) => [
  ('right hand on the cascade', p.rightHand, p.background),
  ('left hand on the cascade', p.leftHand, p.background),
  ('success on the cascade', p.correct, p.background),
  ('error on the cascade', p.error, p.background),
  for (final (name, back) in [('column', p.lane), ('stage', p.road.last)]) ...[
    ('foot on the $name', p.kick, back),
    ('hands on the $name', p.rightHand, back),
  ],
  ('cymbals on the column', p.cymbal, p.lane),
  ('edge of the cymbals on the stage', p.cymbalEdge, p.road.last),
];

void main() {
  final themes = {
    'dark': CymbraTokens.dark,
    'light': CymbraTokens.light,
    'dark, on paper': CymbraTokens.dark.onPaper,
    'light, on paper': CymbraTokens.light.onPaper,
  };
  void check(String theme, List<Pair> pairs, double least) {
    for (final (name, front, back) in pairs) {
      test('$theme: $name', () {
        expect(contrast(front, back), greaterThanOrEqualTo(least));
      });
    }
  }

  for (final MapEntry(key: name, value: tokens) in themes.entries) {
    check(name, textPairs(tokens), 4.5);
    check(name, controlPairs(tokens), 3);
    check(name, playPairs(PlayPalette.fromTokens(tokens)), 3);
    test('$name: the hands never share a success or error colour', () {
      expect({
        tokens.rightHand,
        tokens.leftHand,
        tokens.success,
        tokens.error,
      }, hasLength(4));
    });
  }
  test('Discord button', () {
    expect(
      contrast(DiscordColors.foreground, DiscordColors.background),
      greaterThanOrEqualTo(4.5),
    );
  });
}
