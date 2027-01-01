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

import '../theme/cymbra_tokens.dart';

/// A piece of the drawn kit, from the first one learnt to the last.
enum KitPart { kick, snare, hiHat, tomHigh, tomHiMid, tomLow, tomFloor, crash }

/// How a piece of the drawn kit looks.
enum KitMark {
  /// Drawn in its own colours.
  plain,

  /// Lit: struck, or asked for. Blue for the hands, orange for the foot.
  lit,

  /// Lit in the error colour.
  wrong,

  /// Dashed outline: still to be learnt.
  waiting,

  /// Plain outline: the kit has none.
  absent,

  /// Barely there: the music being looked at is not played on it.
  faint;

  bool get outlined => this == waiting || this == absent;
}

/// The kit of the drawings (`kitF` in `design/music/generator/new.mjs`): the
/// kick, the snare, four toms, the hi-hat and one crash, seen from the seat.
///
/// The drawing is 1000 units wide; the cymbal stands go down to the bottom of
/// the canvas.
class KitPicturePainter extends CustomPainter {
  const KitPicturePainter({
    required this.marks,
    required this.tokens,
    required this.backdrop,
    this.checked = const {},
    this.labels = const {},
    this.labelStyle = const TextStyle(),
    this.compact = false,
  });

  /// A piece left out is [KitMark.plain].
  final Map<KitPart, KitMark> marks;
  final CymbraTokens tokens;

  /// What the kit stands on: it separates a drum from the one behind it.
  final Color backdrop;

  /// The pieces that carry a tick.
  final Set<KitPart> checked;

  /// The names written on the pieces; none when empty.
  final Map<KitPart, String> labels;
  final TextStyle labelStyle;

  /// Smaller ticks, on a phone.
  final bool compact;

  static const double _width = 1000;

  static const _shell = Color(0xFF7A2333);
  static const _shellDark = Color(0xFF4F1521);
  static const _hoop = Color(0xFFE6DECF);
  static const _hoopShade = Color(0xFFA79F92);
  static const _hoopFoot = Color(0xFFCFC7B8);
  static const _brass = Color(0xFFDCCB9F);
  static const _brassRing = Color(0xFFA8925E);
  static const _brassBell = Color(0xFFB79F66);
  static const _brassShade = Color(0xFF8A7647);
  static const _wrongSkin = Color(0xFFFFB9B2);

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / _width;
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..scale(scale);
    _on(canvas, KitPart.kick, () => _kick(canvas, scale));
    final floor = size.height / scale;
    void cymbal(KitPart part, Offset center, double rx) => _on(
      canvas,
      part,
      () => _cymbal(canvas, scale, part, center, rx, floor),
    );
    void drum(KitPart part, Offset center, double rx, double height) =>
        _on(canvas, part, () => _drum(canvas, scale, part, center, rx, height));
    cymbal(KitPart.hiHat, const Offset(135, 235), 112);
    cymbal(KitPart.crash, const Offset(868, 120), 122);
    drum(KitPart.tomHigh, const Offset(352, 150), 78, 84);
    drum(KitPart.tomHiMid, const Offset(516, 128), 78, 84);
    drum(KitPart.tomLow, const Offset(680, 150), 78, 84);
    drum(KitPart.snare, const Offset(262, 335), 104, 78);
    drum(KitPart.tomFloor, const Offset(762, 330), 104, 128);
    canvas.restore();
  }

  KitMark _mark(KitPart part) => marks[part] ?? KitMark.plain;

  /// [draw]s [part], seen through when it is faint.
  void _on(Canvas canvas, KitPart part, VoidCallback draw) {
    final faint = _mark(part) == KitMark.faint;
    if (faint) {
      canvas.saveLayer(null, Paint()..color = const Color(0x4D000000));
    }
    draw();
    if (faint) canvas.restore();
  }

  void _kick(Canvas canvas, double scale) {
    const center = Offset(500, 425);
    const radius = 152.0;
    final mark = _mark(KitPart.kick);
    _glow(canvas, mark, center, radius * 1.12, radius * 1.12, foot: true);
    if (mark.outlined) {
      _outline(
        canvas,
        Path()..addOval(Rect.fromCircle(center: center, radius: radius)),
        mark,
      );
    } else {
      canvas
        ..drawCircle(center, radius, Paint()..color = _shell)
        ..drawCircle(center, radius - 9, Paint()..color = _shellDark)
        ..drawCircle(
          center,
          radius - 14,
          Paint()..color = _skin(mark, const Color(0xFFFFD9A3)),
        )
        ..drawCircle(
          center + const Offset(0, 34),
          24,
          Paint()..color = const Color(0xFFE3D8C2),
        );
    }
    _label(
      canvas,
      scale,
      KitPart.kick,
      center - const Offset(0, 42),
      mark.outlined ? tokens.text : tokens.onPaper.text,
    );
    _tick(
      canvas,
      scale,
      KitPart.kick,
      center + const Offset(radius * .72, -radius * .72),
    );
  }

  void _cymbal(
    Canvas canvas,
    double scale,
    KitPart part,
    Offset center,
    double rx,
    double floor,
  ) {
    final mark = _mark(part);
    final ry = rx * .23;
    canvas.drawLine(
      center,
      Offset(center.dx, floor),
      Paint()
        ..color = tokens.line
        ..strokeWidth = 6,
    );
    _glow(canvas, mark, center, rx * 1.1, ry * 1.7);
    if (mark.outlined) {
      _outline(canvas, Path()..addOval(_oval(center, rx, ry)), mark);
    } else {
      final (plate, ring, bell) = switch (mark) {
        KitMark.lit => const (
          Color(0xFFCFE0FF),
          Color(0xFF6E93CE),
          Color(0xFF7FB2FF),
        ),
        KitMark.wrong => const (
          _wrongSkin,
          Color(0xFFC46A62),
          Color(0xFFD9746B),
        ),
        _ => const (_brass, _brassRing, _brassBell),
      };
      canvas
        ..drawOval(
          _oval(center + const Offset(0, 4), rx, ry),
          Paint()..color = _brassShade,
        )
        ..drawOval(_oval(center, rx, ry), Paint()..color = plate);
      for (final m in const [.8, .6, .42]) {
        canvas.drawOval(
          _oval(center, rx * m, ry * m),
          Paint()
            ..color = ring
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4,
        );
      }
      canvas.drawOval(
        _oval(center - const Offset(0, 3), rx * .18, ry * .3),
        Paint()..color = bell,
      );
    }
    final size = (labelStyle.fontSize ?? 14) / scale;
    _label(
      canvas,
      scale,
      part,
      center + Offset(0, ry + size * 1.2),
      tokens.text,
      behind: backdrop,
    );
    _tick(canvas, scale, part, center + Offset(rx * .8, -ry * .75));
  }

  void _drum(
    Canvas canvas,
    double scale,
    KitPart part,
    Offset center,
    double rx,
    double height,
  ) {
    final mark = _mark(part);
    final ry = rx * .27;
    _glow(canvas, mark, center, rx * 1.14, ry * 2);
    final top = _oval(center, rx, ry);
    final foot = top.shift(Offset(0, height));
    final side = Path()
      ..moveTo(center.dx - rx, center.dy)
      ..lineTo(center.dx - rx, center.dy + height)
      ..arcTo(foot, math.pi, -math.pi, false)
      ..lineTo(center.dx + rx, center.dy);
    if (mark.outlined) {
      _outline(canvas, side, mark);
      _outline(canvas, Path()..addOval(top), mark);
    } else {
      final hoop = Path()
        ..moveTo(center.dx - rx, foot.center.dy - 9)
        ..lineTo(center.dx - rx, foot.center.dy)
        ..arcTo(foot, math.pi, -math.pi, false)
        ..lineTo(center.dx + rx, foot.center.dy - 9)
        ..arcTo(foot.shift(const Offset(0, -9)), 0, math.pi, false)
        ..close();
      side.close();
      canvas
        ..drawPath(side, Paint()..color = _shell)
        ..drawPath(
          side,
          Paint()
            ..color = backdrop
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4,
        )
        ..drawPath(hoop, Paint()..color = _hoopFoot)
        ..drawOval(top.shift(const Offset(0, 5)), Paint()..color = _hoopShade)
        ..drawOval(top, Paint()..color = _hoop)
        ..drawOval(
          _oval(center, rx - 8, ry - 4),
          Paint()..color = _skin(mark, const Color(0xFFA9CBFF)),
        );
    }
    _label(
      canvas,
      scale,
      part,
      center + Offset(0, ry + (height - 9) / 2),
      mark.outlined ? tokens.text : const Color(0xFFFFFFFF),
      maxWidth: rx * 2 - 12,
    );
    _tick(canvas, scale, part, center + Offset(rx * .82, -ry * .9));
  }

  Color _skin(KitMark mark, Color lit) => switch (mark) {
    KitMark.lit => lit,
    KitMark.wrong => _wrongSkin,
    _ => tokens.paper,
  };

  static Rect _oval(Offset center, double rx, double ry) =>
      Rect.fromCenter(center: center, width: rx * 2, height: ry * 2);

  void _glow(
    Canvas canvas,
    KitMark mark,
    Offset center,
    double rx,
    double ry, {
    bool foot = false,
  }) {
    if (mark != KitMark.lit && mark != KitMark.wrong) return;
    final color = mark == KitMark.wrong
        ? tokens.error
        : foot
        ? tokens.leftHand
        : tokens.rightHand;
    canvas.drawOval(
      _oval(center, rx, ry),
      Paint()
        ..color = color.withValues(alpha: .6)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22),
    );
  }

  void _outline(Canvas canvas, Path path, KitMark mark) {
    canvas.drawPath(path, Paint()..color = tokens.surface);
    final line = Paint()
      ..color = tokens.mutedText
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    if (mark == KitMark.absent) {
      canvas.drawPath(path, line);
      return;
    }
    for (final metric in path.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 16) {
        canvas.drawPath(metric.extractPath(at, at + 9), line);
      }
    }
  }

  void _label(
    Canvas canvas,
    double scale,
    KitPart part,
    Offset center,
    Color color, {
    double? maxWidth,
    Color? behind,
  }) {
    final label = labels[part];
    if (label == null) return;
    // On a drum: over two lines when long, and never past its sides.
    final cut = maxWidth != null && label.length > 9
        ? label.lastIndexOf(' ')
        : -1;
    final text = cut < 0 ? label : label.replaceRange(cut, cut + 1, '\n');
    final full = (labelStyle.fontSize ?? 14) / scale;
    TextPainter write(double size) => TextPainter(
      text: TextSpan(
        text: text,
        style: labelStyle.copyWith(color: color, fontSize: size, height: 1.12),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout();
    var painter = write(full);
    if (maxWidth != null && painter.width > maxWidth) {
      final smaller = full * maxWidth / painter.width;
      painter.dispose();
      painter = write(smaller);
    }
    final box = Rect.fromCenter(
      center: center,
      width: painter.width,
      height: painter.height,
    );
    if (behind != null) {
      canvas.drawRect(box.inflate(4), Paint()..color = behind);
    }
    painter.paint(canvas, box.topLeft);
    painter.dispose();
  }

  void _tick(Canvas canvas, double scale, KitPart part, Offset center) {
    if (!checked.contains(part)) return;
    final r = (compact ? 9 : 14) / scale;
    canvas
      ..drawCircle(center, r, Paint()..color = tokens.success)
      ..drawCircle(
        center,
        r,
        Paint()
          ..color = backdrop
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 / scale,
      )
      ..drawPath(
        Path()
          ..moveTo(center.dx - r * .45, center.dy)
          ..relativeLineTo(r * .32, r * .36)
          ..relativeLineTo(r * .6, -r * .68),
        Paint()
          ..color = tokens.brightness == Brightness.dark
              ? const Color(0xFF0B2A1C)
              : const Color(0xFFFFFFFF)
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = r * .24,
      );
  }

  @override
  bool shouldRepaint(KitPicturePainter old) =>
      old.tokens != tokens ||
      old.backdrop != backdrop ||
      old.compact != compact ||
      old.labelStyle != labelStyle ||
      !_same(old.marks, marks) ||
      !_same(old.labels, labels) ||
      old.checked.length != checked.length ||
      !old.checked.containsAll(checked);

  static bool _same(Map<KitPart, Object> a, Map<KitPart, Object> b) =>
      KitPart.values.every((part) => a[part] == b[part]);
}
