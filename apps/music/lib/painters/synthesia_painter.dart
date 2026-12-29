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

import '../state/player_data.dart';
import '../theme/play_palette.dart';
import 'label_cache.dart';
import 'ornament_sign.dart';
import 'piano_layout.dart';

/// Paints the cascade: notes fall towards the keyboard. The bottom of a note
/// reaches the line at its attack; its height is its length.
///
/// Drawings: `Refonte-lecteur-*`.
class SynthesiaPainter extends CustomPainter {
  /// Colours of the theme in force (see [PlayPalette.of]).
  final PlayPalette palette;

  final PianoLayout layout;
  final List<TimedNote> notes;

  /// Playhead in milliseconds.
  final double elapsedMs;

  /// Currently pressed notes (for the "note hit" visual feedback).
  final Set<int> activeNotes;

  /// Visible time window (how many ms span the height).
  final double lookAheadMs;

  /// The name written in a note, or null to leave the notes bare.
  final String Function(TimedNote note)? nameOf;

  /// Style of the names. Its size and colour are the painter's.
  final TextStyle nameStyle;

  /// The smaller sizes of a phone, where only the notes being played and the
  /// next ones are named.
  final bool compact;

  /// While the piece waits for its first note, the onset of that note: it is the
  /// next one, although it already stands on the line.
  final double? openingOnsetMs;

  const SynthesiaPainter({
    required this.palette,
    required this.layout,
    required this.notes,
    required this.elapsedMs,
    required this.activeNotes,
    this.lookAheadMs = 3000,
    this.nameOf,
    this.nameStyle = const TextStyle(),
    this.compact = false,
    this.openingOnsetMs,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = palette.background);
    _paintLanes(canvas, size);

    final hitLineY = size.height;
    final pxPerMs = size.height / lookAheadMs;

    // Same-key successions: a bar whose end abuts the next attack on the same
    // key gets a wider separation notch carved from its release edge, so a
    // repeated note reads as distinct strikes instead of one fused column.
    // (Carved from the END of the earlier bar — the bottom edge is the attack
    // instant and must never move.) [notes] is start-sorted.
    final abuttedRelease = <TimedNote>{};
    final startsByPitch = <int, List<int>>{};
    int? nextStart;
    for (final n in notes) {
      startsByPitch.putIfAbsent(n.pitch, () => <int>[]).add(n.startMs);
      if (n.startMs > elapsedMs && (nextStart ?? n.startMs) >= n.startMs) {
        nextStart = n.startMs;
      }
    }
    for (final n in notes) {
      final end = n.startMs + n.durationMs;
      if (startsByPitch[n.pitch]!.any(
        (s) => s > n.startMs && (s - end).abs() <= 40,
      )) {
        abuttedRelease.add(n);
      }
    }

    // Resolve every visible bar's geometry first, then paint in two passes —
    // all sustain tails underneath, all attack bodies on top — so an attack
    // overlapping another note's tail (e.g. the other hand striking a key the
    // first hand holds) always reads as the event, never as buried paint.
    final bars = <_Bar>[];
    for (final n in notes) {
      if (!layout.contains(n.pitch)) continue;

      // The bottom (head) of the note reaches the hit line at t = startMs.
      final bottomY = hitLineY - (n.startMs - elapsedMs) * pxPerMs;
      final height = n.durationMs * pxPerMs;
      final rawTopY = bottomY - height;
      if (bottomY < 0 || rawTopY > hitLineY) continue;

      // Every bar keeps a little air before whatever follows on the same key;
      // an abutting repeat gets a clearly wider one.
      final sep = (abuttedRelease.contains(n) ? 9.0 : 3.0).clamp(
        0.0,
        height * 0.35,
      );
      final topY = rawTopY + sep;

      final black = PianoLayout.isBlack(n.pitch);
      final width = _widthOf(n.pitch);
      final left = layout.centerX(n.pitch) - width / 2;
      final playing =
          n.startMs <= elapsedMs && elapsedMs < n.startMs + n.durationMs;

      // A merged tie chain splits into the written ATTACK (full-strength bar,
      // up to the first continuation) and the tied SUSTAIN above it (slimmer,
      // quieter, no halo): "strike here, then keep the finger down". Ordinary
      // notes are all attack.
      final sustainFrom = n.sustainFromMs;
      final attackTopY = sustainFrom != null && sustainFrom > n.startMs
          ? (hitLineY - (sustainFrom - elapsedMs) * pxPerMs).clamp(
              topY,
              bottomY,
            )
          : topY;

      final hand = n.staff >= 2 ? palette.leftHand : palette.rightHand;
      bars.add((
        n: n,
        left: left,
        right: left + width,
        topY: topY,
        attackTopY: attackTopY,
        bottomY: bottomY,
        hand: hand,
        fill: playing && activeNotes.contains(n.pitch)
            ? palette.correct
            : playing && palette.playingOutline == null
            ? Color.lerp(hand, palette.highlight, .5)!
            : hand,
        black: black,
        playing: playing,
        next: n.startMs == nextStart,
        named:
            !compact || playing || n.startMs == (openingOnsetMs ?? nextStart),
      ));
    }

    if (palette.playingOutline != null) {
      for (final b in bars) {
        if (!b.playing) continue;
        canvas.drawRect(
          Rect.fromLTRB(b.left, 0, b.right, size.height),
          Paint()..color = b.hand.withValues(alpha: .13),
        );
      }
    }
    for (final b in bars) {
      _paintNeighbour(
        canvas,
        b,
        hitLineY - (b.n.startMs - elapsedMs) * pxPerMs,
        b.n.durationMs * pxPerMs,
      );
    }
    _paintTails(canvas, bars);
    // Struck together, a black key lies over its white neighbours, as on the
    // keyboard: each keeps a side to write its name on.
    bars.sort((a, b) {
      final byStart = a.n.startMs.compareTo(b.n.startMs);
      if (byStart != 0) return byStart;
      if (a.black != b.black) return a.black ? 1 : -1;
      final byPitch = a.n.pitch.compareTo(b.n.pitch);
      return byPitch != 0 ? byPitch : a.n.staff.compareTo(b.n.staff);
    });
    for (final b in bars) {
      _paintAttack(canvas, b);
    }
    for (final (i, b) in bars.indexed) {
      final nameTop = b.named
          ? _paintName(canvas, b, bars.skip(i + 1), hitLineY)
          : null;
      _paintOrnament(canvas, b, nameTop, hitLineY);
    }

    // Notes come out of the top of the screen rather than being cut there.
    final fade = compact ? 24.0 : 60.0;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, fade),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [palette.background, palette.background.withValues(alpha: 0)],
        ).createShader(Rect.fromLTWH(0, 0, size.width, fade)),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, hitLineY - _lineHeight, size.width, _lineHeight),
      Paint()..color = palette.accent,
    );
  }

  /// A note falls as wide as the key it lands on: a black one fills its lane, a
  /// white one leaves a sliver on each side.
  double _widthOf(int pitch) =>
      layout.keyRect(pitch).width * (PianoLayout.isBlack(pitch) ? 1 : .94);

  /// Every black key darkens its lane, every C draws a line, and the light of
  /// the line rises from the bottom.
  void _paintLanes(Canvas canvas, Size size) {
    final lane = Paint()..color = palette.blackLane;
    final octave = Paint()..color = palette.edge;
    for (var p = layout.lowPitch; p <= layout.highPitch; p++) {
      if (PianoLayout.isBlack(p)) {
        final key = layout.keyRect(p);
        canvas.drawRect(
          Rect.fromLTWH(key.left, 0, key.width, size.height),
          lane,
        );
      } else if (p % 12 == 0) {
        canvas.drawRect(
          Rect.fromLTWH(layout.leftEdgeX(p) - .5, 0, 1, size.height),
          octave,
        );
      }
    }
    final glow = Rect.fromLTRB(
      0,
      size.height - (compact ? 50 : 110),
      size.width,
      size.height,
    );
    canvas.drawRect(
      glow,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            palette.accent.withValues(alpha: 0),
            palette.accent.withValues(alpha: .16),
          ],
        ).createShader(glow),
    );
  }

  /// Sustain tails, with the stretch under any same-key attack carved out:
  /// another strike on a held key interrupts the hold (the player must release
  /// and re-strike), so the tail yields around it.
  void _paintTails(Canvas canvas, List<_Bar> bars) {
    for (final b in bars) {
      final tailBottom = b.attackTopY;
      if (tailBottom <= b.topY) continue; // no sustain segment
      final tailInset = (b.right - b.left) * 0.22;

      // Blocked y-ranges: other bars' attack segments on the same key, padded
      // so a clear seam separates tail and strike.
      final blocked = <(double, double)>[
        for (final o in bars)
          if (!identical(o.n, b.n) && o.n.pitch == b.n.pitch)
            (o.attackTopY - 3, o.bottomY + 3),
      ]..sort((a, c) => a.$1.compareTo(c.$1));

      var segStart = b.topY;
      void drawSeg(double from, double to) {
        if (to - from < 2) return;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(b.left + tailInset, from, b.right - tailInset, to),
            const Radius.circular(4),
          ),
          Paint()..color = b.fill.withValues(alpha: 0.38),
        );
      }

      for (final (from, to) in blocked) {
        if (to <= segStart || from >= tailBottom) continue;
        drawSeg(segStart, from.clamp(segStart, tailBottom));
        segStart = to.clamp(segStart, tailBottom);
      }
      drawSeg(segStart, tailBottom);
    }
  }

  void _paintAttack(Canvas canvas, _Bar b) {
    final rect = Rect.fromLTRB(b.left, b.attackTopY, b.right, b.bottomY);
    if (rect.height <= 0) return;
    final radius = Radius.circular(math.min(compact ? 4 : 7, rect.height / 2));
    final top = b.attackTopY > b.topY ? Radius.zero : radius;
    final shape = RRect.fromRectAndCorners(
      rect,
      topLeft: top,
      topRight: top,
      bottomLeft: radius,
      bottomRight: radius,
    );
    // Only what is to be played now, and what comes next, glows.
    if (b.playing || b.next) {
      canvas.drawRRect(
        shape.inflate(1),
        Paint()
          ..color = b.fill.withValues(alpha: b.playing ? .95 : .35)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, compact ? 6 : 10),
      );
    }
    // A hairline of background keeps the edge crisp over whatever is under it:
    // a tail, a glow, the note of the white key beside a black one.
    canvas
      ..drawRRect(shape.inflate(.75), Paint()..color = palette.background)
      ..drawRRect(shape, Paint()..color = b.fill);
    if (b.playing && palette.playingOutline != null) {
      canvas.drawRRect(
        // Inside the note, which stays as wide as its key.
        shape.deflate(compact ? 1 : 1.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = compact ? 2 : 3
          ..color = palette.playingOutline!,
      );
    }
  }

  /// The strip of the note an ornament alternates with: as long as the note it
  /// goes with, pale and dashed, for nobody has to play it.
  void _paintNeighbour(Canvas canvas, _Bar b, double bottom, double height) {
    final pitch = b.n.ornament?.shownNeighbour?.pitch;
    if (pitch == null || !layout.contains(pitch)) return;
    final width = _widthOf(pitch);
    final strip = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        layout.centerX(pitch) - width / 2,
        bottom - height,
        width,
        math.max(0, height - 2),
      ),
      Radius.circular(math.min(compact ? 4 : 7, height / 2)),
    );
    canvas.drawRRect(strip, Paint()..color = b.hand.withValues(alpha: .08));
    final (dash, gap) = compact ? (4.0, 3.0) : (8.0, 6.0);
    final outline = Path();
    for (final metric in (Path()..addRRect(strip)).computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += dash + gap) {
        outline.addPath(metric.extractPath(at, at + dash), Offset.zero);
      }
    }
    canvas.drawPath(
      outline,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = compact ? 1.4 : 2
        ..color = b.hand.withValues(alpha: .7),
    );
  }

  /// The ornament of [b], inside it and over its name, whose top is [nameTop]
  /// when it is written.
  void _paintOrnament(Canvas canvas, _Bar b, double? nameTop, double hitLineY) {
    final kind = b.n.ornament?.kind;
    if (kind == null || b.attackTopY >= hitLineY) return;
    final bottom = math.min(b.bottomY, hitLineY - _lineHeight);
    final space = math.min(
      compact ? 4.25 : 8.5,
      (b.right - b.left - 2) / ornamentWidth(kind),
    );
    final height = ornamentHeight(kind) * space;
    final x = (b.left + b.right) / 2;
    final highest = math.max(b.attackTopY, 0) + _leastAir;
    // As drawn; closer to the name in a short note.
    final least = (nameTop ?? bottom) - 2 * _leastAir;
    var baseline = math.min(bottom - (compact ? 28.5 : 49.5), least);
    if (baseline - height < highest) {
      baseline = math.min(highest + height, least);
    }
    if (baseline - height < highest - .01) return;
    drawOrnament(canvas, kind, x, baseline, space, palette.labelOnLitKey);
  }

  /// Writes the name of [b] inside it, at the bottom of what is seen of it: once
  /// the note goes under the line, its name stays above. [over] are the bars
  /// painted on top of it. Returns the top of the name, when there is room for it.
  double? _paintName(
    Canvas canvas,
    _Bar b,
    Iterable<_Bar> over,
    double hitLineY,
  ) {
    final name = nameOf?.call(b.n);
    if (name == null) return null;
    // Under the line, what is left of a tied note is its slim tail: its name
    // is written over it, in the colour of the text.
    final onTail = b.attackTopY >= hitLineY;
    final color = onTail ? palette.text : palette.labelOnLitKey;
    final top = onTail ? b.topY : b.attackTopY;
    final bottom = math.min(b.bottomY, hitLineY - _lineHeight);

    // Chosen for the whole height of the note, so that nothing changes as it goes
    // down; and less the line, so that it is still there when the note is played.
    final whole = onTail ? b.attackTopY - b.topY : b.bottomY - b.attackTopY;
    final tallest = whole - _lineHeight - 2 * _leastAir;
    var label = _labelIn(name, Size(b.right - b.left, tallest), b, color);
    if (label == null) return null;
    final air = math.min(
      compact ? 4.4 : 8.6,
      (whole - _lineHeight - label.height) / 2,
    );
    final baseline = bottom - air;
    final (left, right) = _shownOf(b, over, baseline - label.height, baseline);
    if (right - left < b.right - b.left) {
      if (right <= left) return null;
      label = _labelIn(
        name,
        Size(right - left, label.height),
        b,
        color,
        tight: true,
      );
      if (label == null) return null;
    }
    // A name leaves with its note, never cut.
    if (baseline - label.height - _leastAir < math.max(top, 0) - .01) {
      return null;
    }
    _paintLabel(canvas, label, (left + right) / 2, baseline);
    return baseline - label.height;
  }

  /// The sides of what shows of [b] between [top] and [bottom]: beside another
  /// note of a tight chord, the name moves to the part of its note that shows.
  static (double, double) _shownOf(
    _Bar b,
    Iterable<_Bar> over,
    double top,
    double bottom,
  ) {
    var left = b.left, right = b.right;
    for (final o in over) {
      if (o.bottomY < top || o.attackTopY > bottom) continue;
      if (o.left >= right || o.right <= left) continue;
      if (o.left + o.right > b.left + b.right) {
        right = math.min(right, o.left);
      } else {
        left = math.max(left, o.right);
      }
    }
    return (left, right);
  }

  static void _paintLabel(
    Canvas canvas,
    _Label label,
    double x,
    double baseline,
  ) {
    final (:letter, :sign, :height, :upright) = label;
    if (upright) {
      canvas
        ..save()
        ..translate(x + _capOf(letter) / 2, baseline)
        ..rotate(-math.pi / 2);
      _paintAt(canvas, letter, letter.width / 2, 0);
      canvas.restore();
    } else if (sign == null) {
      _paintAt(canvas, letter, x, baseline);
    } else {
      _paintAt(canvas, letter, x, baseline - height + _capOf(letter));
      _paintAt(canvas, sign, x, baseline);
    }
  }

  static void _paintAt(
    Canvas canvas,
    TextPainter text,
    double x,
    double baseline,
  ) => text.paint(
    canvas,
    Offset(
      x - text.width / 2,
      baseline - text.computeDistanceToActualBaseline(TextBaseline.alphabetic),
    ),
  );

  /// The hit line, drawn over the notes.
  static const double _lineHeight = 2.5;

  /// Height of a capital over its baseline.
  static double _capOf(TextPainter text) =>
      text.text!.style!.fontSize! * _capital;

  /// Height of a capital, and of the line of an accidental under it, for a size
  /// of 1.
  static const double _capital = .72;
  static const double _signLine = 1.03;

  /// Smallest name worth writing, and the smallest that is comfortable to read.
  double get _smallestName => compact ? 6 : 8;
  static const double _comfortableName = 9;

  /// Least room over and under a name, inside its note.
  static const double _leastAir = 2;

  /// The black keys of a phone under this width have their names written upwards,
  /// all of them: across, the longest would be too small to read.
  static const double _narrowKey = 17.5;

  /// [name] as it fits in the [space] of a note with a margin on both sides:
  /// across it, or along it on the narrow black keys of a phone. Null when it
  /// does not fit. [tight]: beside another note, where the margin is smaller.
  _Label? _labelIn(
    String name,
    Size space,
    _Bar b,
    Color color, {
    bool tight = false,
  }) =>
      (compact && b.black && space.width < _narrowKey
          ? _labelAlong(name, space, color)
          : null) ??
      _labelAcross(name, space, b, color, tight: tight);

  /// [name] read upwards, along the note.
  _Label? _labelAlong(String name, Size space, Color color) {
    const most = 11.0;
    // Clear of the outline a played note has in some themes. An accidental is a
    // little taller than a capital.
    final room = palette.playingOutline == null
        ? space.width * .72
        : space.width - 5;
    final long = cachedLabel(name, nameStyle, most, color).width;
    final fits = [most, room / .8, most * space.height / long].reduce(math.min);
    final size = (fits * 5).floor() / 5;
    if (size < _smallestName) return null;
    final letter = cachedLabel(name, nameStyle, size, color);
    return (letter: letter, sign: null, height: letter.width, upright: true);
  }

  /// The size a name has when its note leaves it the room.
  double _wantedName(String name, _Bar b) {
    if (compact) return 11;
    if (name.length > 3) return 10.5;
    return b.black ? 11.5 : 13;
  }

  /// The margin on each side of a name, as a part of the width of its note.
  double _nameMargin(_Bar b, {required bool tight}) {
    if (!compact) return .1;
    if (!tight) return .14;
    return b.playing && palette.playingOutline != null ? .11 : .1;
  }

  /// [name] across the note: on one line, else with its accidental under it.
  _Label? _labelAcross(
    String name,
    Size space,
    _Bar b,
    Color color, {
    bool tight = false,
  }) {
    final wanted = _wantedName(name, b);
    final room = space.width * (1 - 2 * _nameMargin(b, tight: tight));
    TextPainter? fitting(String text, double most, double least) {
      if (most < least) return null;
      final usual = cachedLabel(text, nameStyle, most, color);
      if (usual.width <= room) return usual;
      // By steps, so that a few sizes are laid out and kept.
      final size = (most * room / usual.width * 5).floor() / 5;
      return size < least ? null : cachedLabel(text, nameStyle, size, color);
    }

    final cut = name.indexOf(RegExp('[♯♭]'));
    final line = fitting(
      name,
      math.min(wanted, space.height / _capital),
      cut > 0 ? _comfortableName : _smallestName,
    );
    if (line != null) {
      return (letter: line, sign: null, height: _capOf(line), upright: false);
    }
    if (cut <= 0) return null;
    // Two lines take the height of 1.75 letters.
    final most = math.min(wanted, space.height / (_capital + _signLine));
    final letter = fitting(name.substring(0, cut), most, _smallestName);
    if (letter == null) return null;
    final size = letter.text!.style!.fontSize!;
    final sign = fitting(
      name.substring(cut),
      math.min(
        math.min(size * 1.15, wanted * .82),
        (space.height - size * _capital) / _signLine,
      ),
      _smallestName,
    );
    if (sign == null) return null;
    return (
      letter: letter,
      sign: sign,
      height: _capOf(letter) + sign.text!.style!.fontSize! * _signLine,
      upright: false,
    );
  }

  @override
  bool shouldRepaint(SynthesiaPainter old) =>
      old.palette != palette ||
      old.elapsedMs != elapsedMs ||
      old.activeNotes != activeNotes ||
      old.notes != notes ||
      old.compact != compact ||
      old.openingOnsetMs != openingOnsetMs ||
      (old.nameOf == null) != (nameOf == null) ||
      old.nameStyle != nameStyle ||
      old.layout.width != layout.width ||
      old.layout.lowPitch != layout.lowPitch ||
      old.layout.highPitch != layout.highPitch;
}

/// A name laid out: [height] goes from the top of its letter to its lowest
/// baseline. [upright]: it is read upwards, along the note.
typedef _Label = ({
  TextPainter letter,
  TextPainter? sign,
  double height,
  bool upright,
});

typedef _Bar = ({
  TimedNote n,
  double left,
  double right,
  double topY,
  double attackTopY,
  double bottomY,
  Color hand,
  Color fill,
  bool black,
  bool playing,
  bool next,
  bool named,
});
