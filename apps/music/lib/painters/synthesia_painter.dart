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

import '../state/player_data.dart';
import '../theme/play_palette.dart';
import 'piano_layout.dart';

/// "Synthesia" rendering (waterfall): colored rectangles fall from the top of
/// the screen toward the keyboard line. The X axis maps to the keys (via
/// [PianoLayout]), the Y axis to time.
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

  const SynthesiaPainter({
    required this.palette,
    required this.layout,
    required this.notes,
    required this.elapsedMs,
    required this.activeNotes,
    this.lookAheadMs = 3000,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Midnight Navy background.
    canvas.drawRect(Offset.zero & size, Paint()..color = palette.background);

    final hitLineY = size.height; // bottom of the area = keyboard line
    final pxPerMs = size.height / lookAheadMs;

    // Hit line (subtle) at the bottom.
    canvas.drawLine(
      Offset(0, hitLineY - 1),
      Offset(size.width, hitLineY - 1),
      Paint()
        ..color = palette.edge.withValues(alpha: 0.6)
        ..strokeWidth = 1,
    );

    // Same-key successions: a bar whose end abuts the next attack on the same
    // key gets a wider separation notch carved from its release edge, so a
    // repeated note reads as distinct strikes instead of one fused column.
    // (Carved from the END of the earlier bar — the bottom edge is the attack
    // instant and must never move.) [notes] is start-sorted.
    final abuttedRelease = <TimedNote>{};
    final startsByPitch = <int, List<int>>{};
    for (final n in notes) {
      startsByPitch.putIfAbsent(n.pitch, () => <int>[]).add(n.startMs);
    }
    for (final n in notes) {
      final end = n.startMs + n.durationMs;
      final starts = startsByPitch[n.pitch]!;
      if (starts.any((s) => s > n.startMs && (s - end).abs() <= 40)) {
        abuttedRelease.add(n);
      }
    }

    // Resolve every visible bar's geometry first, then paint in two passes —
    // all sustain tails underneath, all attack bodies on top — so an attack
    // overlapping another note's tail (e.g. the other hand striking a key the
    // first hand holds) always reads as the event, never as buried paint.
    final bars =
        <
          ({
            TimedNote n,
            double left,
            double right,
            double topY,
            double attackTopY,
            double bottomY,
            Color base,
          })
        >[];
    for (final n in notes) {
      if (!layout.contains(n.pitch)) continue;

      // The bottom (head) of the note reaches the hit line at t = startMs.
      final bottomY = hitLineY - (n.startMs - elapsedMs) * pxPerMs;
      final height = n.durationMs * pxPerMs;
      final rawTopY = bottomY - height;

      // Off screen: skip.
      if (bottomY < 0 || rawTopY > hitLineY) continue;

      // Separation notch at the release edge: every bar keeps a little air
      // before whatever follows on the same key; an abutting repeat gets a
      // clearly wider one so the re-strike is unmissable.
      final sep = (abuttedRelease.contains(n) ? 9.0 : 3.0).clamp(
        0.0,
        height * 0.35,
      );
      final topY = rawTopY + sep;

      final r = layout.keyRect(n.pitch);
      // Slight inset to give breathing room between columns.
      final inset = r.width * 0.12;

      // Falling notes are coloured by hand (right = blue, left = amber): a
      // brighter tint in the hit zone ("play now"), success green once held.
      final handColor = n.staff >= 2 ? palette.leftHand : palette.rightHand;
      final inHitZone =
          n.startMs <= elapsedMs && elapsedMs < n.startMs + n.durationMs;
      final Color base;
      if (inHitZone && activeNotes.contains(n.pitch)) {
        base = palette.correct; // well played
      } else if (inHitZone) {
        base = Color.lerp(handColor, palette.highlight, 0.4)!; // play now
      } else {
        base = handColor; // upcoming, by hand
      }

      // A merged tie chain splits into the written ATTACK (full-strength bar,
      // up to the first continuation) and the tied SUSTAIN above it (slimmer,
      // quieter, no halo): "strike here, then keep the finger down". Ordinary
      // notes are all attack.
      final sustainFrom = n.sustainFromMs;
      var attackTopY = topY;
      if (sustainFrom != null && sustainFrom > n.startMs) {
        attackTopY = (hitLineY - (sustainFrom - elapsedMs) * pxPerMs).clamp(
          topY,
          bottomY,
        );
      }

      bars.add((
        n: n,
        left: r.left + inset,
        right: r.left + r.width - inset,
        topY: topY,
        attackTopY: attackTopY,
        bottomY: bottomY,
        base: base,
      ));
    }

    // Pass 1 — sustain tails, with the stretch under any same-key attack
    // carved out: another strike on a held key interrupts the hold (the
    // player must release and re-strike), so the tail yields around it
    // instead of running underneath as ambiguous paint.
    for (final b in bars) {
      final tailBottom = b.attackTopY;
      if (tailBottom <= b.topY) continue; // no sustain segment
      final tailInset = (b.right - b.left) * 0.22;

      // Blocked y-ranges: other bars' attack segments on the same key, padded
      // so a clear seam separates tail and strike.
      final blocked = <(double, double)>[
        for (final o in bars)
          if (!identical(o, b) && o.n.pitch == b.n.pitch)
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
          Paint()..color = b.base.withValues(alpha: 0.38),
        );
      }

      for (final (from, to) in blocked) {
        if (to <= segStart || from >= tailBottom) continue;
        drawSeg(segStart, from.clamp(segStart, tailBottom));
        segStart = to.clamp(segStart, tailBottom);
      }
      drawSeg(segStart, tailBottom);
    }

    // Pass 2 — attack bodies (halo, gradient, strike cap), always on top.
    for (final b in bars) {
      final rect = Rect.fromLTRB(b.left, b.attackTopY, b.right, b.bottomY);
      if (rect.height <= 0) continue;
      final hasTail = b.attackTopY > b.topY;
      final rrect = RRect.fromRectAndCorners(
        rect,
        topLeft: Radius.circular(hasTail ? 0 : 4),
        topRight: Radius.circular(hasTail ? 0 : 4),
        bottomLeft: const Radius.circular(4),
        bottomRight: const Radius.circular(4),
      );

      // Halo (attack segment only — a haloed sustain bled into neighbours).
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = b.base.withValues(alpha: 0.55)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );

      // A hairline of background around the body keeps its edge crisp over
      // whatever sits underneath (a sustain tail, a neighbour's halo).
      canvas.drawRRect(
        rrect.inflate(0.75),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = palette.background,
      );

      // Vertical gradient for volume.
      final gradient = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [b.base.withValues(alpha: 0.85), b.base],
      ).createShader(rect);
      canvas.drawRRect(rrect, Paint()..shader = gradient);

      // Bright strike cap on the attack edge: every strike — a repeat above
      // all — pops as its own event.
      final capH = (4.0).clamp(0.0, rect.height * 0.3);
      if (capH > 0) {
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTRB(b.left, b.bottomY - capH, b.right, b.bottomY),
            bottomLeft: const Radius.circular(4),
            bottomRight: const Radius.circular(4),
          ),
          Paint()..color = Color.lerp(b.base, palette.highlight, 0.45)!,
        );
      }
    }
  }

  @override
  bool shouldRepaint(SynthesiaPainter old) =>
      old.palette != palette ||
      old.elapsedMs != elapsedMs ||
      old.activeNotes != activeNotes ||
      old.notes != notes ||
      old.layout.width != layout.width;
}
