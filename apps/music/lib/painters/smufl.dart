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

/// SMuFL (Standard Music Font Layout) glyph rendering with the Bravura font.
///
/// Glyphs are positioned in *staff spaces* (the distance between two staff
/// lines). Bravura is designed so 1 em = 4 staff spaces, so a glyph drawn at
/// `fontSize = 4 * staffSpace` renders at the right size, and the font's
/// alphabetic baseline coincides with the SMuFL origin (y = 0). Metric/anchor
/// constants below are copied from `bravura_metadata.json`.
class Smufl {
  Smufl._();

  static const String fontFamily = 'Bravura';

  // --- Glyph codepoints (SMuFL standard) ---------------------------------
  static const String noteheadBlack = '\u{E0A4}';
  static const String noteheadHalf = '\u{E0A3}';
  static const String noteheadWhole = '\u{E0A2}';

  // X-form note heads for cymbals (change: add-drum-notation-render),
  // following the duration class like the ordinary heads above.
  static const String noteheadXBlack = '\u{E0A9}';
  static const String noteheadXHalf = '\u{E0A8}';
  static const String noteheadXWhole = '\u{E0A7}';

  // Complete note glyphs (head + stem + flag), for naming a rhythmic figure in
  // running text — the painters build their notes from heads and stems instead.
  static const String noteWhole = '\u{E1D2}';
  static const String noteHalfUp = '\u{E1D3}';
  static const String noteQuarterUp = '\u{E1D5}';
  static const String note8thUp = '\u{E1D7}';
  static const String note16thUp = '\u{E1D9}';

  /// A small slurred note played just before the next one (`graceNoteAcciacca`).
  static const String graceNoteStemUp = '\u{E562}';

  // Ornament signs. "Short trill" is the mordent that goes up, the plain sign;
  // "mordent" is the one with a stroke, which goes down.
  static const String ornamentTrill = '\u{E566}';
  static const String ornamentTurn = '\u{E567}';
  static const String ornamentShortTrill = '\u{E56C}';
  static const String ornamentMordent = '\u{E56D}';

  static const String gClef = '\u{E050}';
  static const String fClef = '\u{E062}';
  static const String cClef = '\u{E05C}';

  /// Percussion clef (SMuFL `unpitchedPercussionClef1`, change:
  /// add-drum-notation-render). Drawn centred on the middle staff line, not on
  /// a clef `line` like G/F/C.
  static const String percussionClef = '\u{E069}';

  static const String flag8thUp = '\u{E240}';
  static const String flag8thDown = '\u{E241}';
  static const String flag16thUp = '\u{E242}';
  static const String flag16thDown = '\u{E243}';
  static const String flag32ndUp = '\u{E244}';
  static const String flag32ndDown = '\u{E245}';

  /// The flag of a lone note taking [count] flags, null without any.
  static String? flag(int count, {required bool up}) => count < 1
      ? null
      : String.fromCharCode(
          0xE240 + 2 * (math.min(count, 5) - 1) + (up ? 0 : 1),
        );

  /// How far past the end of the stem the flags reach, in staff spaces.
  static double flagOvershoot(int count) => .8 * (count - 2).clamp(0, 3);

  static const String accidentalFlat = '\u{E260}';
  static const String accidentalNatural = '\u{E261}';
  static const String accidentalSharp = '\u{E262}';
  static const String accidentalDoubleSharp = '\u{E263}';
  static const String accidentalDoubleFlat = '\u{E264}';

  static const String restWhole = '\u{E4E3}';
  static const String restHalf = '\u{E4E4}';
  static const String restQuarter = '\u{E4E5}';
  static const String rest8th = '\u{E4E6}';
  static const String rest16th = '\u{E4E7}';
  static const String rest32nd = '\u{E4E8}';
  static const String rest64th = '\u{E4E9}';
  static const String rest128th = '\u{E4EA}';

  /// The rest as long as the note taking [count] flags, from the eighth on.
  static String shortRest(int count) =>
      String.fromCharCode(0xE4E6 + count.clamp(1, 5) - 1);

  static const String augmentationDot = '\u{E1E7}';
  static const String brace = '\u{E000}';

  // Repeat notation (change: add-repeat-unrolling).
  static const String segno = '\u{E047}';
  static const String coda = '\u{E048}';
  static const String repeatDots = '\u{E043}';
  static const String repeat1Bar = '\u{E500}';
  static const String repeat2Bars = '\u{E501}';

  /// Time-signature digit glyph for 0–9 (timeSig0 = U+E080).
  static String timeSigDigit(int d) => String.fromCharCode(0xE080 + d);

  /// Time-signature number as a glyph string (each digit a timeSig glyph).
  static String timeSigNumber(int n) =>
      n.toString().split('').map((c) => timeSigDigit(int.parse(c))).join();

  /// Tuplet number as a glyph string (tuplet0 = U+E880), e.g. the "3" of a
  /// triplet.
  static String tupletNumber(int n) => n
      .toString()
      .split('')
      .map((c) => String.fromCharCode(0xE880 + int.parse(c)))
      .join();

  // Vertical positions (diatonic staff steps from the treble bottom line E4,
  // each step = half a staff space) of key-signature accidentals, in fifths
  // order. Bass-clef positions are these minus 2.
  static const List<int> _sharpSteps = [8, 5, 9, 6, 3, 7, 4]; // F C G D A E B
  static const List<int> _flatSteps = [4, 7, 3, 6, 2, 5, 1]; // B E A D G C F

  /// Draws a key signature (sharps/flats in fifths order) on one staff whose
  /// bottom line is at [staffBottom]; returns the width it consumed.
  static double drawKeySignature(
    Canvas canvas,
    double xStart,
    double staffBottom,
    double s,
    int fifths,
    bool isBass,
    Color color,
  ) {
    if (fifths == 0) return 0;
    final sharps = fifths > 0;
    final steps = sharps ? _sharpSteps : _flatSteps;
    final glyph = sharps ? accidentalSharp : accidentalFlat;
    final count = fifths.abs().clamp(0, 7);
    const adv = 0.95;
    for (var i = 0; i < count; i++) {
      final step = steps[i] - (isBass ? 2 : 0);
      draw(
        canvas,
        glyph,
        xStart + i * adv * s,
        staffBottom - step * (s / 2),
        s,
        color,
      );
    }
    return count * adv * s + s * 0.4;
  }

  /// Staff steps of the old signature's accidentals that a change to
  /// [newFifths] cancels: a step keeps its accidental only if the new signature
  /// alters the same step the same way.
  static List<int> _cancelledSteps(int oldFifths, int newFifths) {
    final oldSteps = oldFifths > 0 ? _sharpSteps : _flatSteps;
    final oldCount = oldFifths.abs().clamp(0, 7);
    final kept = (oldFifths > 0) == (newFifths > 0)
        ? newFifths.abs().clamp(0, 7)
        : 0;
    return [for (var i = kept; i < oldCount; i++) oldSteps[i]];
  }

  /// The width [drawKeyChange] consumes, without drawing.
  static double keyChangeWidth(int oldFifths, int newFifths, double s) {
    final added = newFifths.abs().clamp(0, 7);
    final count = _cancelledSteps(oldFifths, newFifths).length + added;
    return count * 0.95 * s + (added > 0 ? s * 0.4 : 0);
  }

  /// Draws a key change from [oldFifths] to [newFifths] at a modulation: a
  /// natural cancels every accidental that leaves the signature (drawn on its
  /// old staff position), then the new signature follows. Returns the width it
  /// consumed. With no accidentals to cancel it is just the new signature.
  static double drawKeyChange(
    Canvas canvas,
    double xStart,
    double staffBottom,
    double s,
    int oldFifths,
    int newFifths,
    bool isBass,
    Color color,
  ) {
    final cancelled = _cancelledSteps(oldFifths, newFifths);

    const adv = 0.95;
    var x = xStart;
    for (final step in cancelled) {
      draw(
        canvas,
        accidentalNatural,
        x,
        staffBottom - (step - (isBass ? 2 : 0)) * (s / 2),
        s,
        color,
      );
      x += adv * s;
    }
    final newWidth = drawKeySignature(
      canvas,
      x,
      staffBottom,
      s,
      newFifths,
      isBass,
      color,
    );
    return (x - xStart) + newWidth;
  }

  /// Draws a time signature (beats over beat-type) centred on a staff whose
  /// bottom line is at [staffBottom]; returns the width it consumed.
  static double drawTimeSignature(
    Canvas canvas,
    double xStart,
    double staffBottom,
    double s,
    int beats,
    int beatType,
    Color color,
  ) {
    final midY = staffBottom - 2 * s; // middle staff line
    final cx = xStart + s * 0.9;
    draw(canvas, timeSigNumber(beats), cx, midY - s, s, color, centerX: true);
    draw(
      canvas,
      timeSigNumber(beatType),
      cx,
      midY + s,
      s,
      color,
      centerX: true,
    );
    return s * 2.2;
  }

  // --- Engraving defaults (staff spaces), from bravura_metadata.json ------
  static const double staffLineThickness = 0.13;
  static const double stemThickness = 0.12;
  static const double beamThickness = 0.5;
  static const double legerLineThickness = 0.16;
  static const double legerLineExtension = 0.4;
  static const double thinBarlineThickness = 0.16;
  static const double thickBarlineThickness = 0.5;

  // noteheadBlack: bbox width and stem-attachment anchors (staff spaces).
  static const double noteheadWidth = 1.18;
  static const double stemUpAnchorX = 1.18;
  static const double stemUpAnchorY = 0.168;
  static const double stemDownAnchorX = 0.0;
  static const double stemDownAnchorY = -0.168;

  /// Dynamics letter glyphs (p/m/f/r/s/z/n) for composing markings like "pp".
  static const Map<String, String> _dynLetters = {
    'p': '\u{E520}',
    'm': '\u{E521}',
    'f': '\u{E522}',
    'r': '\u{E523}',
    's': '\u{E524}',
    'z': '\u{E525}',
    'n': '\u{E526}',
  };

  /// Accidental glyph for a MusicXML accidental token, or null if unsupported.
  static String? accidental(String token) => switch (token) {
    'flat' => accidentalFlat,
    'natural' => accidentalNatural,
    'sharp' => accidentalSharp,
    'double-sharp' => accidentalDoubleSharp,
    'sharp-sharp' => accidentalDoubleSharp,
    'flat-flat' => accidentalDoubleFlat,
    _ => null,
  };

  /// Clef glyph for a MusicXML clef sign (G/F/C/percussion), defaulting to
  /// treble. The percussion sign is mapped **explicitly** (change:
  /// add-drum-notation-render): the default-to-treble fallback below would
  /// otherwise silently draw a G clef on a drum staff, and no "a clef is
  /// drawn" assertion could catch it.
  static String clef(String sign) => switch (sign) {
    'F' => fClef,
    'C' => cClef,
    'percussion' => percussionClef,
    _ => gClef,
  };

  /// Composes a dynamics glyph string (e.g. "pp", "mf") from letter glyphs.
  static String dynamics(String token) {
    final buf = StringBuffer();
    for (final ch in token.toLowerCase().split('')) {
      final g = _dynLetters[ch];
      if (g != null) buf.write(g);
    }
    return buf.toString();
  }

  /// Builds a laid-out [TextPainter] for [glyph] at the given [staffSpace].
  static TextPainter painterFor(String glyph, double staffSpace, Color color) {
    return TextPainter(
      text: TextSpan(
        text: glyph,
        style: TextStyle(
          fontFamily: fontFamily,
          fontSize: staffSpace * 4,
          color: color,
          height: 1.0,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  }

  /// Paints [glyph] so its SMuFL origin lands at ([x], [baselineY]).
  ///
  /// When [centerX] is true, [x] is the horizontal centre of the glyph's
  /// advance box instead of its left edge.
  static void draw(
    Canvas canvas,
    String glyph,
    double x,
    double baselineY,
    double staffSpace,
    Color color, {
    bool centerX = false,
  }) {
    if (glyph.isEmpty) return;
    final tp = painterFor(glyph, staffSpace, color);
    final baseline = tp.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    final dx = centerX ? x - tp.width / 2 : x;
    tp.paint(canvas, Offset(dx, baselineY - baseline));
  }
}
