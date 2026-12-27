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

  /// The smaller sizes of a phone, where only the notes to play now have room
  /// for a name.
  final bool compact;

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
      final width = layout.whiteWidth * (black ? .84 : .94);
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
    _paintTails(canvas, bars);
    for (final b in bars) {
      _paintAttack(canvas, b);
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
      Rect.fromLTWH(0, hitLineY - 2.5, size.width, 2.5),
      Paint()..color = palette.accent,
    );
  }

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
        shape,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = palette.playingOutline!,
      );
    }
    _paintName(canvas, b, rect);
  }

  void _paintName(Canvas canvas, _Bar b, Rect rect) {
    final name = nameOf?.call(b.n);
    if (name == null || (compact && !b.playing)) return;
    final wanted = compact
        ? 11.0
        : name.length > 3
        ? 10.5
        : b.black
        ? 11.5
        : 13.0;
    var text = cachedLabel(name, nameStyle, wanted, palette.labelOnLitKey);
    final room = rect.width - 3;
    if (text.width > room) {
      final size = (wanted * room / text.width * 2).floor() / 2;
      if (size < 7) return;
      text = cachedLabel(name, nameStyle, size, palette.labelOnLitKey);
    }
    if (rect.height < text.height + 4) return;
    text.paint(
      canvas,
      Offset(
        rect.center.dx - text.width / 2,
        rect.bottom - text.height - (compact ? 2 : 6),
      ),
    );
  }

  @override
  bool shouldRepaint(SynthesiaPainter old) =>
      old.palette != palette ||
      old.elapsedMs != elapsedMs ||
      old.activeNotes != activeNotes ||
      old.notes != notes ||
      old.compact != compact ||
      (old.nameOf == null) != (nameOf == null) ||
      old.nameStyle != nameStyle ||
      old.layout.width != layout.width ||
      old.layout.lowPitch != layout.lowPitch ||
      old.layout.highPitch != layout.highPitch;
}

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
});
