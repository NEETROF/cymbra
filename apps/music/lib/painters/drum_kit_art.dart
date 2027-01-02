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

/// The drawn kit, as one object: its layout, its painting, and the areas the
/// player strikes. The drum aimed at, the lane its notes fall down and its name
/// are the same object, so geometry and painting live together: a touch area
/// computed elsewhere drifts from what the eye sees.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../layout/device_class.dart';
import '../state/drum_kit.dart';
import '../theme/kit_colors.dart';
import '../theme/play_palette.dart';
import 'label_cache.dart';

/// The state of the moment, for the three views that draw the kit.
class DrumKitPaint {
  const DrumKitPaint({
    required this.palette,
    required this.struck,
    required this.nowMs,
    this.expected = const {},
    this.waitPulse = 0,
    this.playable = const {},
    this.labels = const [],
    this.kickLabel = '',
    this.labelStyle = const TextStyle(),
  });

  final PlayPalette palette;

  /// Wall-clock stamps per surface (lane index or [kPedalSurface]).
  final Map<int, double> struck;
  final double nowMs;

  /// The surfaces to strike now: they are lit.
  final Set<int> expected;

  /// 0..1 breathing of the lit pieces while the piece waits for them.
  final double waitPulse;

  /// The surfaces this run can be played on. The others are drawn faded, not
  /// removed: the row keeps its order and its widths. Empty: all of them.
  final Set<int> playable;

  /// Localised names, aligned with the lanes.
  final List<String> labels;
  final String kickLabel;
  final TextStyle labelStyle;

  /// Flash of [surface], 0 when it was not struck recently.
  double flashOf(int surface) {
    final at = struck[surface];
    return at == null ? 0 : struckFlashIntensity(struckMs: at, nowMs: nowMs);
  }

  /// How strongly [surface] is lit, 0 to 1.
  double lightOf(int surface) => math.max(
    flashOf(surface),
    expected.contains(surface) ? 1 - 0.45 * waitPulse : 0,
  );

  bool isPlayable(int surface) =>
      playable.isEmpty || playable.contains(surface);

  /// Whether the kit looks the same at the next frame.
  bool get _still =>
      (waitPulse == 0 || expected.isEmpty) &&
      struck.keys.every((s) => flashOf(s) == 0);
}

/// The kit alone in its own band, under the staff.
class DrumKitPainter extends CustomPainter {
  const DrumKitPainter({
    required this.lanes,
    required this.state,
    this.hasKick = true,
  });

  final List<DrumLane> lanes;
  final DrumKitPaint state;
  final bool hasKick;

  DrumKitArt artFor(Size size) =>
      DrumKitArt(lanes: lanes, size: size, top: 0, hasKick: hasKick);

  @override
  void paint(Canvas canvas, Size size) => artFor(size).paint(canvas, state);

  @override
  bool shouldRepaint(DrumKitPainter old) => true;
}

enum _Shape { cymbal, drum }

/// The kit for [lanes], in the band between [top] and the bottom of [size].
///
/// Drawings: `Refonte-batterie-cascade-*` (up to four pieces, each drawn large
/// around the bass drum) and `Refonte-batterie-grand-kit-*` (one column each).
@immutable
class DrumKitArt {
  const DrumKitArt({
    required this.lanes,
    required this.size,
    required this.top,
    this.hasKick = true,
  });

  final List<DrumLane> lanes;
  final Size size;

  /// Where the kit starts: the notes land here.
  final double top;
  final bool hasKick;

  /// Height of the kit in or under a [view]. On a narrow one it follows the
  /// width: at full size the pieces would hide each other's names.
  static double bandFor(Size view) {
    if (view.height < 500) return view.height * 0.32;
    final band = math.min(view.height * 0.295, 250.0);
    return view.width < kNarrowWidth
        ? math.min(band, math.max(view.width * 0.27, 170))
        : band;
  }

  /// A tablet held upright: the pieces stand further apart for their size.
  bool get _narrow => _band >= 160 && size.width < kNarrowWidth;

  double get _band => size.height - top;

  /// The drawings are written for a band of 244.
  double get _q => _band / 244;

  /// More pieces than fit around the bass drum: one column each.
  bool get isLarge => lanes.length > 4;

  // --- columns ---------------------------------------------------------------

  /// Bounds of the columns of a large kit. The score and the legend stand on
  /// its left, except on a phone.
  (double, double) get _columns {
    final (from, to) = _band < 160
        ? (size.width * 0.029, size.width * 0.995)
        : _narrow
        ? (size.width * 0.14, size.width * 0.97)
        : (size.width * 0.182, size.width * 0.904);
    final width = math.min(to - from, size.width * 0.131 * lanes.length);
    final middle = (from + to) / 2;
    return (middle - width / 2, middle + width / 2);
  }

  double get _unit {
    final (from, to) = _columns;
    return (to - from) / math.max(lanes.length, 1);
  }

  /// Width of the column the notes of a piece fall down.
  double get laneWidth =>
      isLarge ? _unit * 0.88 : size.width * (_band < 160 ? 0.125 : 0.115);

  /// Horizontal centre of the piece for [lane], and of its column. A small kit
  /// keeps its order and leaves the middle to the bass drum.
  double centreXOf(int lane) {
    if (isLarge) return _columns.$1 + _unit * (lane + 0.5);
    final left = (lanes.length + 1) ~/ 2;
    if (_narrow) {
      if (lane < left) return size.width * (0.36 - 0.21 * (left - 1 - lane));
      return size.width *
          (lanes.length - left == 1 ? 0.81 : 0.71 + 0.155 * (lane - left));
    }
    if (lane < left) return size.width * (0.385 - 0.15 * (left - 1 - lane));
    final right = lanes.length - left;
    return size.width * (right == 1 ? 0.745 : 0.715 + 0.15 * (lane - left));
  }

  /// Ends of the hit line, of the kick bars and of the bar lines.
  (double, double) get span {
    if (isLarge) return _columns;
    if (lanes.isEmpty) return (size.width * 0.15, size.width * 0.85);
    final reach = laneWidth * 0.72;
    final last = centreXOf(lanes.length - 1);
    return (
      centreXOf(0) - reach,
      math.max(last, hasKick ? size.width * 0.66 : last) + reach,
    );
  }

  // --- pieces ----------------------------------------------------------------

  static _Shape _shapeOf(DrumLane lane) => switch (lane.role) {
    KitPieceRole.hiHat ||
    KitPieceRole.ride ||
    KitPieceRole.crash => _Shape.cymbal,
    // The hi-hat played with its pedal alone.
    KitPieceRole.other when lane.gmNumbers.contains(44) => _Shape.cymbal,
    _ => _Shape.drum,
  };

  /// Whether the notes of [lane] are drawn as strokes on a cymbal.
  bool isCymbal(int lane) => _shapeOf(lanes[lane]) == _Shape.cymbal;

  static bool _isFloorTom(DrumLane lane) =>
      lane.gmNumbers.contains(41) || lane.gmNumbers.contains(43);

  /// Top face of the piece, and the height of its shell (none for a cymbal).
  ({Offset centre, double rx, double ry, double shell}) _pieceOf(int lane) {
    final x = centreXOf(lane);
    final q = _q;
    final piece = lanes[lane];
    final snare = piece.role == KitPieceRole.snare;
    ({Offset centre, double rx, double ry, double shell}) at(
      double y,
      double rx,
      double ry, [
      double shell = 0,
    ]) =>
        (centre: Offset(x, top + y * q), rx: rx, ry: ry * q, shell: shell * q);

    if (_shapeOf(piece) == _Shape.cymbal) {
      if (isLarge) {
        final rx = math.min(_unit * 0.52, 92 * q);
        return at(46, rx, rx * 0.23 / q);
      }
      return piece.role == KitPieceRole.hiHat
          ? at(52, 92 * q, 21)
          : at(46, 112 * q, 24);
    }
    if (isLarge) {
      final rx = math.min(_unit * 0.44, 92 * q);
      // On a phone the shells are taller for their width: the names keep a size
      // that can be read.
      if (_band < 160) {
        return snare
            ? at(79, rx, 20, 71)
            : _isFloorTom(piece)
            ? at(71, rx, 20, 87)
            : at(51, rx, 20, 65);
      }
      return snare
          ? at(92, rx, 17, 58)
          : _isFloorTom(piece)
          ? at(84, rx, 17, 86)
          : at(58, rx, 17, 52);
    }
    return snare
        ? at(98, 102 * q, 27, 66)
        : _isFloorTom(piece)
        ? at(92, 100 * q, 25, 92)
        : at(64, 88 * q, 23, 60);
  }

  Offset get _kickCentre => Offset(
    isLarge
        ? (_columns.$1 + _columns.$2) / 2
        : size.width * (_narrow ? 0.57 : 0.545),
    size.height + (isLarge ? (_band < 160 ? 87 : 56) : 22) * _q,
  );

  double get _kickRadius => (isLarge ? (_band < 160 ? 205 : 178) : 165) * _q;

  /// The box of the piece for [lane], large enough for a finger.
  Rect pieceRect(int lane) {
    final p = _pieceOf(lane);
    final rect = Rect.fromLTRB(
      p.centre.dx - p.rx,
      p.centre.dy - p.ry,
      p.centre.dx + p.rx,
      p.centre.dy + p.ry + p.shell,
    );
    final missing = math.max(0.0, 44 - rect.height) / 2;
    return Rect.fromLTRB(
      rect.left,
      rect.top - missing,
      rect.right,
      rect.bottom + missing,
    );
  }

  /// The part of the bass drum in view.
  Rect get kickRect => Rect.fromCircle(
    center: _kickCentre,
    radius: _kickRadius,
  ).intersect(Offset.zero & size);

  /// Which surface a touch at [p] strikes: a lane index, [kPedalSurface] for
  /// the bass drum, or null outside the kit. The pieces stand in front of the
  /// bass drum; around them, the lower half is the bass drum and the upper half
  /// the nearest piece, so that no touch is lost between two drums.
  int? hitTest(Offset p) {
    if (p.dy < top || _band <= 0) return null;
    // The drums are drawn over the cymbals, the snare last.
    for (final cymbals in [false, true]) {
      for (var i = lanes.length - 1; i >= 0; i--) {
        if (isCymbal(i) != cymbals) continue;
        if (pieceRect(i).inflate(4).contains(p)) return i;
      }
    }
    if (hasKick &&
        ((p - _kickCentre).distance <= _kickRadius ||
            p.dy >= top + _band * 0.55)) {
      return kPedalSurface;
    }
    int? best;
    final (from, to) = span;
    var bestDx = p.dx >= from && p.dx <= to
        ? double.infinity
        : isLarge
        ? _unit * 0.75
        : size.width * 0.12;
    for (var i = 0; i < lanes.length; i++) {
      final dx = (p.dx - centreXOf(i)).abs();
      if (dx <= bestDx) (bestDx, best) = (dx, i);
    }
    return best;
  }

  // --- painting --------------------------------------------------------------

  static final _pictures = <Object, ui.Picture>{};

  void paint(Canvas canvas, DrumKitPaint p) {
    if (_band <= 24) return;
    if (!p._still) return _paint(canvas, p);
    // Between two strokes the kit does not change from one frame to the next.
    final key = _PictureKey(this, p);
    var picture = _pictures[key];
    if (picture == null) {
      if (_pictures.length >= 24) {
        for (final old in _pictures.values) {
          old.dispose();
        }
        _pictures.clear();
      }
      final recorder = ui.PictureRecorder();
      _paint(Canvas(recorder), p);
      picture = _pictures[key] = recorder.endRecording();
    }
    canvas.drawPicture(picture);
  }

  void _paint(Canvas canvas, DrumKitPaint p) {
    canvas
      ..save()
      ..clipRect(Rect.fromLTRB(0, 0, size.width, size.height));
    if (hasKick) {
      _faded(canvas, p.isPlayable(kPedalSurface), () => _paintKick(canvas, p));
    }
    for (final cymbals in [true, false]) {
      for (var i = 0; i < lanes.length; i++) {
        if (isCymbal(i) != cymbals) continue;
        _faded(
          canvas,
          p.isPlayable(i),
          () => cymbals ? _paintCymbal(canvas, i, p) : _paintDrum(canvas, i, p),
        );
      }
    }
    canvas.restore();
  }

  void _faded(Canvas canvas, bool playable, VoidCallback paint) {
    if (playable) return paint();
    canvas.saveLayer(null, Paint()..color = const Color(0x47000000));
    paint();
    canvas.restore();
  }

  void _glow(
    Canvas canvas,
    Offset centre,
    double rx,
    double ry,
    Color color,
    double light,
  ) {
    if (light <= 0) return;
    _oval(
      canvas,
      centre,
      rx * 1.12,
      ry * 1.5,
      Paint()
        ..color = color.withValues(alpha: 0.55 * light)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 16 * _q),
    );
  }

  static void _oval(
    Canvas canvas,
    Offset centre,
    double rx,
    double ry,
    Paint paint,
  ) => canvas.drawOval(
    Rect.fromCenter(center: centre, width: 2 * rx, height: 2 * ry),
    paint,
  );

  static Paint _lit(Color idle, Color lit, double light) =>
      Paint()..color = Color.lerp(idle, lit, light)!;

  double get _textSize => _band < 160 ? 12 : (isLarge ? 15 : 16);

  void _paintKick(Canvas canvas, DrumKitPaint p) {
    final c = _kickCentre;
    final r = _kickRadius;
    final q = _q;
    final light = p.lightOf(kPedalSurface);
    _glow(canvas, c, r, r * 0.75, p.palette.kick, light);
    canvas
      ..drawCircle(c, r, Paint()..color = KitColors.shell)
      ..drawCircle(c, r - 7 * q, Paint()..color = KitColors.shellEdge)
      ..drawCircle(
        c,
        r - 12 * q,
        _lit(KitColors.head, KitColors.litKick, light),
      );
    if (!isLarge) {
      canvas.drawCircle(
        c - Offset(0, 46 * q),
        20 * q,
        Paint()..color = KitColors.patch,
      );
    }
    _name(
      canvas,
      p.kickLabel,
      Offset(c.dx, size.height - (isLarge ? 32 : 67) * q),
      r * 1.3,
      KitColors.headText,
      p,
      lit: light > 0,
    );
  }

  void _paintCymbal(Canvas canvas, int lane, DrumKitPaint p) {
    final (:centre, :rx, :ry, shell: _) = _pieceOf(lane);
    final q = _q;
    final light = p.lightOf(lane);
    final size = _textSize;
    final nameY = centre.dy + ry + size * 1.25;
    final stand = Paint()
      ..color = p.palette.edge
      ..strokeWidth = 4 * q;
    // The stand stops around the name.
    canvas
      ..drawLine(centre, Offset(centre.dx, nameY - size * 0.75), stand)
      ..drawLine(
        Offset(centre.dx, nameY + size * 0.8),
        Offset(centre.dx, this.size.height),
        stand,
      );
    _glow(canvas, centre, rx, ry, p.palette.rightHand, light);
    _oval(
      canvas,
      centre + Offset(0, 2.5 * q),
      rx,
      ry,
      Paint()..color = KitColors.brassEdge,
    );
    _oval(
      canvas,
      centre,
      rx,
      ry,
      _lit(KitColors.brass, KitColors.litBrass, light),
    );
    final ring = _lit(KitColors.brassRing, KitColors.litRing, light)
      ..style = PaintingStyle.stroke;
    for (final k in const [0.8, 0.6, 0.42]) {
      _oval(canvas, centre, rx * k, ry * k, ring);
    }
    _oval(
      canvas,
      centre - Offset(0, 2 * q),
      rx * 0.18,
      ry * 0.3,
      _lit(KitColors.brassBell, KitColors.litBell, light),
    );
    _name(
      canvas,
      lane < p.labels.length ? p.labels[lane] : '',
      Offset(centre.dx, nameY),
      isLarge ? _unit - 6 : rx * 2.2,
      light > 0 ? p.palette.rightHand : p.palette.mutedText,
      p,
      lit: light > 0,
      lines: 1,
    );
  }

  void _paintDrum(Canvas canvas, int lane, DrumKitPaint p) {
    final (:centre, :rx, :ry, :shell) = _pieceOf(lane);
    final q = _q;
    final light = p.lightOf(lane);
    _glow(canvas, centre, rx, ry * 1.3, p.palette.rightHand, light);
    Path side(double from, double height) {
      final y = centre.dy + from;
      Rect face(double y) => Rect.fromCenter(
        center: Offset(centre.dx, y),
        width: 2 * rx,
        height: 2 * ry,
      );
      return Path()
        ..moveTo(centre.dx - rx, y)
        ..lineTo(centre.dx - rx, y + height)
        ..arcTo(face(y + height), math.pi, -math.pi, false)
        ..lineTo(centre.dx + rx, y)
        ..arcTo(face(y), 0, math.pi, false)
        ..close();
    }

    canvas
      ..drawPath(side(0, shell), Paint()..color = KitColors.shell)
      ..drawPath(side(shell - 7 * q, 7 * q), Paint()..color = KitColors.hoop);
    _oval(
      canvas,
      centre + Offset(0, 4 * q),
      rx,
      ry,
      Paint()..color = KitColors.hoopShade,
    );
    _oval(canvas, centre, rx, ry, Paint()..color = KitColors.rim);
    _oval(
      canvas,
      centre,
      rx - 7 * q,
      ry - 3 * q,
      _lit(KitColors.head, KitColors.litHead, light),
    );
    _name(
      canvas,
      lane < p.labels.length ? p.labels[lane] : '',
      Offset(centre.dx, centre.dy + ry + (shell - 6 * q) / 2),
      2 * rx - 8 * q,
      KitColors.shellText,
      p,
      lit: light > 0,
    );
  }

  /// A name centred on [centre], on two lines when it is wider than [room].
  void _name(
    Canvas canvas,
    String text,
    Offset centre,
    double room,
    Color color,
    DrumKitPaint p, {
    required bool lit,
    int lines = 2,
  }) {
    if (text.isEmpty) return;
    final style = p.labelStyle.copyWith(
      fontWeight: lit ? FontWeight.w800 : FontWeight.w600,
    );
    var size = _textSize;
    TextPainter word(String text) => cachedLabel(text, style, size, color);
    var rows = [text];
    final cut = text.lastIndexOf(' ');
    if (lines > 1 && cut > 0 && word(text).width > room) {
      rows = [text.substring(0, cut), text.substring(cut + 1)];
    }
    final widest = rows.map((r) => word(r).width).reduce(math.max);
    // Longer still: smaller, down to what can be read.
    if (widest > room) size = math.max(10, size * room / widest);
    final height = size * 1.08;
    for (final (i, row) in rows.indexed) {
      final label = word(row);
      label.paint(
        canvas,
        centre +
            Offset(
              -label.width / 2,
              (i - (rows.length - 1) / 2) * height - label.height / 2,
            ),
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      other is DrumKitArt &&
      listEquals(other.lanes, lanes) &&
      other.size == size &&
      other.top == top &&
      other.hasKick == hasKick;

  @override
  int get hashCode => Object.hash(lanes.length, size, top, hasKick);
}

/// Everything a still kit depends on.
class _PictureKey {
  _PictureKey(this.art, this.state);

  final DrumKitArt art;
  final DrumKitPaint state;

  @override
  bool operator ==(Object other) =>
      other is _PictureKey &&
      other.art == art &&
      other.state.palette == state.palette &&
      setEquals(other.state.expected, state.expected) &&
      setEquals(other.state.playable, state.playable) &&
      listEquals(other.state.labels, state.labels) &&
      other.state.kickLabel == state.kickLabel &&
      other.state.labelStyle == state.labelStyle;

  @override
  int get hashCode => Object.hash(
    art,
    state.palette,
    Object.hashAllUnordered(state.expected),
    Object.hashAllUnordered(state.playable),
  );
}
