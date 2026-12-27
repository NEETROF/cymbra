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

import '../state/piano_catalog.dart' show SoundFamily;

/// What a sound looks like. The [key] is the text the server sends for a
/// catalogue sound; [home] and [ownKit] stand for the sounds the player added.
///
/// Drawings: `Refonte-sons-*`, `Refonte-batterie-sons-*`; recipes `KB` and `KT`
/// of `design/music/generator/new.mjs`.
enum SoundModel {
  upright('upright', SoundFamily.keyboard),
  felt('felt', SoundFamily.keyboard),
  grand('grand', SoundFamily.keyboard),
  harpsichord('harpsichord', SoundFamily.keyboard),
  electric('electric', SoundFamily.keyboard),
  organ('organ', SoundFamily.keyboard),
  home('home', SoundFamily.keyboard),
  standardKit('standard', SoundFamily.percussion),
  jazzKit('jazz', SoundFamily.percussion),
  rockKit('rock', SoundFamily.percussion),
  studioKit('studio', SoundFamily.percussion),
  electronicKit('electronic', SoundFamily.percussion),
  drumMachine('drum_machine', SoundFamily.percussion),
  ownKit('own_kit', SoundFamily.percussion);

  const SoundModel(this.key, this.family);

  final String key;
  final SoundFamily family;

  /// The model a catalogue sound of [family] names, or null when it names none,
  /// one this app does not know, or one of the other instrument.
  static SoundModel? fromKey(String? key, SoundFamily family) {
    for (final model in values) {
      if (model.key == key && model.family == family && !model.isAdded) {
        return model;
      }
    }
    return null;
  }

  /// The picture of a sound of [family] without a known model.
  static SoundModel defaultOf(SoundFamily family) => switch (family) {
    SoundFamily.keyboard => upright,
    SoundFamily.percussion => standardKit,
  };

  /// The picture of a sound of [family] the player added.
  static SoundModel addedOf(SoundFamily family) => switch (family) {
    SoundFamily.keyboard => home,
    SoundFamily.percussion => ownKit,
  };

  bool get isAdded => this == home || this == ownKit;
}

/// The painter of [model], over a width of [octaves] when it is a keyboard.
CustomPainter soundPicturePainter(
  SoundModel model, {
  int octaves = 2,
  double keysTop = .2,
}) => switch (model.family) {
  SoundFamily.keyboard => KeyboardPicturePainter(
    KeyboardRecipe.of(model),
    octaves: octaves,
    keysTop: keysTop,
  ),
  SoundFamily.percussion => KitPicturePainter(model),
};

/// What sets a keyboard apart, besides its three colours.
enum KeyboardDetail { none, feltStrip, brassLine, panel, secondKeyboard }

/// Colours and detail of one keyboard.
class KeyboardRecipe {
  const KeyboardRecipe(
    this.body,
    this.naturals,
    this.sharps, [
    this.detail = KeyboardDetail.none,
  ]);

  factory KeyboardRecipe.of(SoundModel model) => switch (model) {
    SoundModel.felt => const KeyboardRecipe(
      Color(0xFF1A151F),
      Color(0xFFFBF7EC),
      Color(0xFF1B1621),
      KeyboardDetail.feltStrip,
    ),
    SoundModel.home => const KeyboardRecipe(
      Color(0xFF7C4E30),
      Color(0xFFF6EAD0),
      Color(0xFF2A1D18),
    ),
    SoundModel.grand => const KeyboardRecipe(
      Color(0xFF0E0B12),
      Color(0xFFFFFDF6),
      Color(0xFF100C14),
      KeyboardDetail.brassLine,
    ),
    SoundModel.harpsichord => const KeyboardRecipe(
      Color(0xFF7A3F2B),
      Color(0xFF2E2430),
      Color(0xFFEFE4CC),
    ),
    SoundModel.electric => const KeyboardRecipe(
      Color(0xFF3B4150),
      Color(0xFFFAFAFC),
      Color(0xFF20232C),
      KeyboardDetail.panel,
    ),
    SoundModel.organ => const KeyboardRecipe(
      Color(0xFF4B2F22),
      Color(0xFFF3E6C8),
      Color(0xFF2A1B16),
      KeyboardDetail.secondKeyboard,
    ),
    _ => const KeyboardRecipe(
      Color(0xFF1A151F),
      Color(0xFFFBF7EC),
      Color(0xFF1B1621),
    ),
  };

  final Color body;
  final Color naturals;
  final Color sharps;
  final KeyboardDetail detail;
}

const _naturalSteps = [0, 2, 4, 5, 7, 9, 11];

/// The naturals followed by a sharp, within an octave.
const _beforeSharp = {0, 1, 3, 4, 5};

/// Rectangles of the keys of one row, the same for drawing and for touching.
class KeyRow {
  const KeyRow({
    required this.width,
    required this.top,
    required this.height,
    required this.octaves,
  });

  final double width;
  final double top;
  final double height;
  final int octaves;

  int get naturals => 7 * octaves;
  double get _step => width / naturals;

  /// Half steps from the first key to the natural number [index].
  static int semitoneOf(int index) =>
      index ~/ 7 * 12 + _naturalSteps[index % 7];

  static bool hasSharp(int index) => _beforeSharp.contains(index % 7);

  Rect natural(int index) =>
      Rect.fromLTWH(index * _step + .7, top, _step - 1.4, height);

  Rect sharpAfter(int index) => Rect.fromLTWH(
    (index + 1) * _step - _step * .29,
    top - 2,
    _step * .58,
    height * .62,
  );

  /// Half steps from the first key to the one at [position], or null beside
  /// the keys.
  int? semitoneAt(Offset position) {
    if (position.dy < top - 2 || position.dy > top + height) return null;
    for (var i = 0; i < naturals; i++) {
      if (hasSharp(i) && sharpAfter(i).contains(position)) {
        return semitoneOf(i) + 1;
      }
    }
    final index = (position.dx / _step).floor();
    return index < 0 || index >= naturals ? null : semitoneOf(index);
  }
}

/// A keyboard seen from the front, cut at the edges of the picture.
class KeyboardPicturePainter extends CustomPainter {
  const KeyboardPicturePainter(
    this.recipe, {
    this.octaves = 2,
    this.keysTop = .2,
    this.playable = false,
    this.pressed = const {},
    this.pressedColor = const Color(0x00000000),
  });

  /// The violet of a key held down, on ivory.
  static Color pressedOn(Brightness brightness) => switch (brightness) {
    Brightness.dark => const Color(0xFF9C78EE),
    Brightness.light => const Color(0xFF8B5FE3),
  };

  final KeyboardRecipe recipe;
  final int octaves;

  /// Where the keys start, as a part of the height.
  final double keysTop;

  /// One keyboard to touch, whatever the detail of the recipe.
  final bool playable;

  /// Keys held down, in half steps from the first one.
  final Set<int> pressed;
  final Color pressedColor;

  /// The row one touches in a picture of [size].
  KeyRow playRow(Size size) => KeyRow(
    width: size.width,
    top: size.height * keysTop,
    height: size.height * (1 - keysTop) + 6,
    octaves: octaves,
  );

  @override
  void paint(Canvas canvas, Size size) {
    final Size(:width, :height) = size;
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..drawRect(Offset.zero & size, Paint()..color = recipe.body);
    if (recipe.detail == KeyboardDetail.secondKeyboard && !playable) {
      _row(
        canvas,
        KeyRow(
          width: width,
          top: height * .1,
          height: height * .4,
          octaves: octaves,
        ),
      );
      canvas.drawRect(
        Rect.fromLTWH(0, height * .5, width, height * .1),
        Paint()..color = recipe.body,
      );
      _row(
        canvas,
        KeyRow(
          width: width,
          top: height * .6,
          height: height * .42,
          octaves: octaves,
        ),
      );
    } else {
      _row(canvas, playRow(size));
      _detail(canvas, size, height * keysTop);
    }
    canvas.restore();
  }

  void _detail(Canvas canvas, Size size, double top) {
    final Size(:width, :height) = size;
    switch (recipe.detail) {
      case KeyboardDetail.feltStrip:
        canvas.drawRect(
          Rect.fromLTWH(0, top - height * .06, width, height * .12),
          Paint()..color = const Color(0xFFA63A4A),
        );
      case KeyboardDetail.brassLine:
        canvas.drawRect(
          Rect.fromLTWH(
            0,
            top - height * .05,
            width,
            math.max(2, height * .025),
          ),
          Paint()..color = const Color(0xFFD3AE5A),
        );
      case KeyboardDetail.panel:
        for (var i = 0; i < 5; i++) {
          canvas.drawCircle(
            Offset(width * (.08 + i * .075), top * .5),
            math.min(6, top * .26),
            Paint()..color = const Color(0xFFC9CEDA),
          );
        }
      case KeyboardDetail.none || KeyboardDetail.secondKeyboard:
        break;
    }
  }

  void _row(Canvas canvas, KeyRow row) {
    final step = row.width / row.naturals;
    void key(Rect rect, double radius, int semitone, Color color) =>
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, Radius.circular(radius)),
          Paint()..color = pressed.contains(semitone) ? pressedColor : color,
        );
    for (var i = 0; i < row.naturals; i++) {
      key(
        row.natural(i),
        math.min(5, step * .1),
        KeyRow.semitoneOf(i),
        recipe.naturals,
      );
    }
    for (var i = 0; i < row.naturals; i++) {
      if (!KeyRow.hasSharp(i)) continue;
      key(
        row.sharpAfter(i),
        math.min(4, step * .08),
        KeyRow.semitoneOf(i) + 1,
        recipe.sharps,
      );
    }
  }

  @override
  bool shouldRepaint(KeyboardPicturePainter old) =>
      old.recipe != recipe ||
      old.octaves != octaves ||
      old.keysTop != keysTop ||
      old.playable != playable ||
      old.pressedColor != pressedColor ||
      old.pressed.length != pressed.length ||
      !old.pressed.containsAll(pressed);
}

/// The pieces of one drum kit. Lengths are parts of a picture 100 high.
class KitRecipe {
  const KitRecipe({
    required this.background,
    required this.shell,
    required this.kick,
    required this.toms,
    this.crash = false,
    this.ride = false,
    this.wideRide = false,
    this.floorTom = false,
    this.pads = false,
  });

  factory KitRecipe.of(SoundModel model) => switch (model) {
    SoundModel.jazzKit => const KitRecipe(
      background: Color(0xFFEADBC2),
      shell: Color(0xFFB9793E),
      kick: 25,
      toms: 1,
      ride: true,
      wideRide: true,
    ),
    SoundModel.ownKit => const KitRecipe(
      background: Color(0xFFE4E2EA),
      shell: Color(0xFF3F5F8A),
      kick: 33,
      toms: 2,
      crash: true,
    ),
    SoundModel.rockKit => const KitRecipe(
      background: Color(0xFFD9D3DD),
      shell: Color(0xFF17131C),
      kick: 43,
      toms: 2,
      crash: true,
      ride: true,
      floorTom: true,
    ),
    SoundModel.studioKit => const KitRecipe(
      background: Color(0xFFEFE6D4),
      shell: Color(0xFF2F5D50),
      kick: 33,
      toms: 3,
      crash: true,
      ride: true,
      floorTom: true,
    ),
    SoundModel.electronicKit => const KitRecipe(
      background: Color(0xFF262A35),
      shell: Color(0xFF12141B),
      kick: 22,
      toms: 3,
      crash: true,
      ride: true,
      floorTom: true,
      pads: true,
    ),
    _ => const KitRecipe(
      background: Color(0xFFEFE6D4),
      shell: Color(0xFF7A2333),
      kick: 35,
      toms: 1,
      crash: true,
    ),
  };

  final Color background;
  final Color shell;

  /// Radius of the bass drum.
  final double kick;
  final int toms;
  final bool crash;
  final bool ride;
  final bool wideRide;
  final bool floorTom;

  /// Rubber pads instead of drums and cymbals.
  final bool pads;
}

/// A drum kit seen from the front, or the panel of a drum machine.
class KitPicturePainter extends CustomPainter {
  const KitPicturePainter(this.model);

  final SoundModel model;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    if (model == SoundModel.drumMachine) {
      _DrumMachine(canvas, size).paint();
    } else {
      _Kit(canvas, size, KitRecipe.of(model)).paint();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(KitPicturePainter old) => old.model != model;
}

void _ellipse(Canvas canvas, Offset centre, double rx, double ry, Paint paint) {
  canvas.drawOval(
    Rect.fromCenter(center: centre, width: rx * 2, height: ry * 2),
    paint,
  );
}

class _Kit {
  _Kit(this.canvas, this.size, this.recipe)
    : unit = math.min(size.height / 100 * 1.12, size.width / 196);

  final Canvas canvas;
  final Size size;
  final KitRecipe recipe;

  /// Length of one part of the recipe.
  final double unit;

  Color get _head =>
      recipe.pads ? const Color(0xFF3A4050) : const Color(0xFFFBF6EA);
  Color get _rim =>
      recipe.pads ? const Color(0xFF7FB2FF) : const Color(0xFFCFC7B8);
  Color get _stand =>
      recipe.pads ? const Color(0xFF6B7284) : const Color(0xFF8D8595);

  Offset _at(double x, double y) =>
      Offset(size.width / 2 + (x + 4) * unit, size.height - (87.5 - y) * unit);

  void _oval(double x, double y, double rx, double ry, Color color) =>
      _ellipse(canvas, _at(x, y), rx * unit, ry * unit, Paint()..color = color);

  void _standAt(double x, double y) => canvas.drawLine(
    _at(x, y),
    Offset(_at(x, y).dx, size.height + 4),
    Paint()
      ..color = _stand
      ..strokeWidth = 2 * unit,
  );

  void _cymbal(double x, double y, double r) {
    _standAt(x, y);
    _oval(
      x,
      y + 1.6,
      r,
      r * .2,
      recipe.pads ? const Color(0xFF0C0E13) : const Color(0xFF8A6F35),
    );
    _oval(x, y, r, r * .2, recipe.pads ? _head : const Color(0xFFD8B45E));
    if (recipe.pads) {
      _ellipse(
        canvas,
        _at(x, y),
        r * unit,
        r * .2 * unit,
        Paint()
          ..color = _rim
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2 * unit,
      );
    }
    _oval(
      x,
      y - .6,
      r * .2,
      r * .07,
      recipe.pads ? _rim : const Color(0xFFA8842F),
    );
  }

  void _drum(double x, double y, double r, double depth) {
    final centre = _at(x, y);
    final shell = _shell(
      centre,
      r * unit,
      r * .26 * unit,
      (recipe.pads ? 5 : depth) * unit,
    );
    canvas
      ..drawPath(shell, Paint()..color = recipe.shell)
      ..drawPath(
        shell,
        Paint()
          ..color = recipe.background
          ..style = PaintingStyle.stroke
          ..strokeWidth = unit,
      );
    _oval(x, y, r, r * .26, _rim);
    _oval(x, y, r - 1.4, r * .26 - .9, _head);
  }

  void paint() {
    canvas.drawRect(Offset.zero & size, Paint()..color = recipe.background);
    if (recipe.crash) _cymbal(-40, 14, 21);
    if (recipe.ride) {
      recipe.wideRide ? _cymbal(46, 20, 30) : _cymbal(62, 16, 24);
    }
    _cymbal(-76, 46, 18);

    final kick = recipe.kick;
    final kickY = 88 - kick * .55;
    _oval(0, kickY, kick, kick, recipe.shell);
    _oval(0, kickY, kick - 3, kick - 3, _rim);
    _oval(0, kickY, kick - 4.2, kick - 4.2, _head);
    _oval(
      0,
      kickY,
      kick * .22,
      kick * .22,
      recipe.shell.withValues(alpha: .85),
    );

    final tomY = kickY - kick - (recipe.wideRide ? 16 : 11);
    final tomXs = switch (recipe.toms) {
      1 => const [0.0],
      2 => const [-16.0, 16.0],
      _ => const [-29.0, 0.0, 29.0],
    };
    for (final x in tomXs) {
      _drum(x, tomY, recipe.toms == 3 ? 13 : 14, 15);
    }
    _standAt(-47, 60);
    _drum(-47, 62, 18, 12);
    if (recipe.floorTom || recipe.wideRide) {
      _drum(recipe.floorTom ? 56 : 50, 58, 18, 34);
    }
  }
}

/// The side of a drum, open at the top.
Path _shell(Offset centre, double rx, double ry, double depth) => Path()
  ..moveTo(centre.dx - rx, centre.dy)
  ..relativeLineTo(0, depth)
  ..relativeArcToPoint(
    Offset(2 * rx, 0),
    radius: Radius.elliptical(rx, ry),
    clockwise: false,
  )
  ..relativeLineTo(0, -depth)
  ..close();

class _DrumMachine {
  const _DrumMachine(this.canvas, this.size);

  static const _panel = Color(0xFF23262F);
  static const _groups = [
    Color(0xFFD5473C),
    Color(0xFFE98A2E),
    Color(0xFFF0C84A),
    Color(0xFFF4EFE3),
  ];
  static const _lit = {0, 4, 6, 10, 12};

  final Canvas canvas;
  final Size size;

  void _knob(int index, Offset centre, double radius, double stroke) {
    final angle = (-130 + index * 37) * math.pi / 180;
    canvas
      ..drawCircle(centre, radius, Paint()..color = const Color(0xFFC9CEDA))
      ..drawLine(
        centre,
        centre + Offset(math.sin(angle), -math.cos(angle)) * radius * .85,
        Paint()
          ..color = _panel
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round,
      );
  }

  void _pad(int index, Rect pad, double radius, Offset light, double size) =>
      canvas
        ..drawRRect(
          RRect.fromRectAndRadius(pad, Radius.circular(radius)),
          Paint()..color = _groups[index >> 2],
        )
        ..drawCircle(
          light,
          size,
          Paint()
            ..color = _lit.contains(index)
                ? const Color(0xFFFF6A5C)
                : const Color(0xFF4A4F5D),
        );

  void paint() {
    canvas.drawRect(Offset.zero & size, Paint()..color = _panel);
    size.height > size.width ? _tall() : _wide();
  }

  /// Two rows of each, for the unlock window of a phone.
  void _tall() {
    const margin = 22.0;
    final inner = size.width - 2 * margin;
    for (var i = 0; i < 8; i++) {
      _knob(
        i,
        Offset(margin + (i % 4 + .5) * inner / 4, 44 + (i >> 2) * 54),
        17,
        3.4,
      );
    }
    final step = inner / 8;
    for (var i = 0; i < 16; i++) {
      final x = margin + (i % 8) * step;
      final y = 158.0 + (i >> 3) * 70;
      _pad(
        i,
        Rect.fromLTWH(x + 2.5, y, step - 5, 46),
        4,
        Offset(x + step / 2, y - 10),
        2.4,
      );
    }
  }

  void _wide() {
    final Size(:width, :height) = size;
    final margin = width * .05;
    final inner = width - 2 * margin;
    final radius = math.min(height * .09, width * .022);
    for (var i = 0; i < 8; i++) {
      _knob(
        i,
        Offset(margin + (i + .5) * inner / 8, height * .23),
        radius,
        math.max(1.6, radius * .22),
      );
    }
    final step = inner / 16;
    for (var i = 0; i < 16; i++) {
      final x = margin + i * step;
      _pad(
        i,
        Rect.fromLTWH(
          x + step * .1,
          height * .5,
          step * .8,
          math.min(height * .4, step * 1.7),
        ),
        step * .12,
        Offset(x + step / 2, height * .43),
        math.max(1.4, step * .07),
      );
    }
  }
}
