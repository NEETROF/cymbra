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

import '../layout/device_class.dart';
import '../state/drum_kit.dart';
import '../state/player_data.dart';
import '../theme/play_palette.dart';
import 'drum_kit_art.dart';
import 'label_cache.dart';

/// What the two views where strokes fall on the kit are drawn from.
class DrumSurfaceData {
  const DrumSurfaceData({
    required this.lanes,
    required this.notes,
    required this.elapsedMs,
    required this.kit,
    this.hasKick = true,
    this.multiVoice = false,
    this.measureStartMs = const [],
    this.beatsMs = const [],
    this.writtenMeasureOf = const [],
    this.speed = 1,
    this.gapMs = 0,
    this.measureLabel = _number,
    this.openLabel = '',
  });

  /// The lanes in presentation order ([PlayerData.presentedDrumLanes]).
  final List<DrumLane> lanes;

  /// The visible notes, in time order, the kick's included.
  final List<TimedNote> notes;
  final double elapsedMs;

  /// The kit under the notes, as it is now.
  final DrumKitPaint kit;
  final bool hasKick;

  /// Whether the score has more than one voice: it tells hands from feet.
  final bool multiVoice;

  /// Start of each played measure, and the time of each of its beats
  /// ([TempoTimeline.beatsMs]; the first beat is the bar line's).
  final List<int> measureStartMs;
  final List<List<double>> beatsMs;

  /// The written measure of each played one, so that a repeat is numbered as
  /// on paper. Empty: the same.
  final List<int> writtenMeasureOf;

  /// Speed of the run, for the window a stroke is accepted in.
  final double speed;

  /// Shortest usual time between two strokes, 0 when unknown.
  final double gapMs;

  /// How a measure is named beside its line, and the word on an open hi-hat.
  final String Function(int measure) measureLabel;
  final String openLabel;

  static String _number(int measure) => '$measure';

  PlayPalette get palette => kit.palette;

  /// The number of the measure played at [slot], as written (from 1).
  int measureNumberAt(int slot) =>
      (slot >= 0 && slot < writtenMeasureOf.length
          ? writtenMeasureOf[slot]
          : slot) +
      1;
}

/// The strokes coming down to the drawn kit: flat in the cascade, in
/// perspective on the stage. A lane says where to aim, so the kick, which the
/// foot plays without aiming, is a bar across all of them. It is drawn beneath
/// the strokes and thinner: over them it would hide the hand's stroke exactly
/// when both fall together.
abstract class DrumSurfacePainter extends CustomPainter {
  const DrumSurfacePainter(this.data);

  final DrumSurfaceData data;

  PlayPalette get palette => data.palette;

  /// Where the strokes land and the kit begins.
  double hitLineY(Size size) => size.height - DrumKitArt.bandFor(size);

  bool isCompact(Size size) => size.height < 500;

  /// The kit's geometry, also used to find which piece is touched.
  DrumKitArt kitArtFor(Size size) => DrumKitArt(
    lanes: data.lanes,
    size: size,
    top: hitLineY(size),
    hasKick: data.hasKick,
  );

  /// The time in view above the hit line.
  double lookAheadMs(Size size);

  void paintBackdrop(Canvas canvas, Size size, DrumKitArt art);

  void paintRule(
    Canvas canvas,
    Size size,
    DrumKitArt art,
    double inMs, {
    int? measure,
  });

  void paintKick(
    Canvas canvas,
    Size size,
    DrumKitArt art,
    double inMs,
    double light,
  );

  void paintStroke(
    Canvas canvas,
    Size size,
    DrumKitArt art,
    int lane,
    DrumStroke stroke,
  );

  @override
  void paint(Canvas canvas, Size size) {
    final art = kitArtFor(size);
    final hit = hitLineY(size);
    paintBackdrop(canvas, size, art);
    canvas
      ..save()
      ..clipRect(Rect.fromLTRB(0, 0, size.width, hit));
    _paintRules(canvas, size, art);

    final ahead = lookAheadMs(size);
    final window = strokeToleranceMsAt(data.speed);
    final notes = data.notes;
    // The notes are in time order: only those in view are looked at.
    final first = _firstFrom(data.elapsedMs - window);
    var end = first;
    while (end < notes.length && notes[end].startMs <= data.elapsedMs + ahead) {
      end++;
    }
    for (var i = end - 1; i >= first; i--) {
      if (!kKickGmNumbers.contains(notes[i].pitch)) continue;
      final inMs = notes[i].startMs - data.elapsedMs;
      paintKick(canvas, size, art, inMs, _lightOf(kPedalSurface, inMs, window));
    }
    // Far first: the near ones stand in front.
    for (var i = end - 1; i >= first; i--) {
      final note = notes[i];
      if (kKickGmNumbers.contains(note.pitch)) continue;
      final lane = laneIndexOf(data.lanes, note.pitch);
      if (lane == null) continue;
      final inMs = note.startMs - data.elapsedMs;
      paintStroke(canvas, size, art, lane, (
        inMs: inMs,
        light: _lightOf(lane, inMs, window),
        cymbal: art.isCymbal(lane),
        open: isOpenHiHat(note.pitch),
        foot: isFootNote(note, multiVoice: data.multiVoice),
        past: inMs < 0 ? (1 + inMs / window).clamp(0.0, 1.0) : 1.0,
      ));
    }
    paintFade(canvas, size);
    canvas.restore();

    final (from, to) = art.span;
    canvas.drawLine(
      Offset(from, hit),
      Offset(to, hit),
      Paint()
        ..color = palette.accent
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    art.paint(canvas, data.kit);
  }

  int _firstFrom(double ms) {
    var low = 0;
    var high = data.notes.length;
    while (low < high) {
      final middle = (low + high) >> 1;
      if (data.notes[middle].startMs < ms) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low;
  }

  /// A stroke is lit while its piece is to be struck now or has just been,
  /// never for having arrived: that would teach to follow the picture instead
  /// of the beat.
  double _lightOf(int surface, double inMs, double window) =>
      inMs.abs() <= window ? data.kit.lightOf(surface) : 0;

  /// The metre of the score itself: a line and a name for each measure, a faint
  /// line for each beat.
  void _paintRules(Canvas canvas, Size size, DrumKitArt art) {
    final now = data.elapsedMs;
    final ahead = lookAheadMs(size);
    final starts = data.measureStartMs;
    for (var m = 0; m < starts.length; m++) {
      if (starts[m] > now + ahead) break;
      if (m + 1 < starts.length && starts[m + 1] < now) continue;
      if (m < data.beatsMs.length) {
        for (final beat in data.beatsMs[m].skip(1)) {
          final inMs = beat - now;
          if (inMs >= 0 && inMs <= ahead) paintRule(canvas, size, art, inMs);
        }
      }
      final inMs = starts[m] - now;
      if (inMs >= 0) {
        paintRule(canvas, size, art, inMs, measure: data.measureNumberAt(m));
      }
    }
  }

  /// The far end melts into the background.
  void paintFade(Canvas canvas, Size size) {
    final height = isCompact(size) ? 20.0 : 44.0;
    final rect = Rect.fromLTWH(0, 0, size.width, height);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [palette.background, palette.background.withValues(alpha: 0)],
        ).createShader(rect),
    );
  }

  /// The name of a measure, ending at [right].
  void paintMeasure(Canvas canvas, Size size, int measure, Offset right) {
    final compact = isCompact(size);
    final short =
        compact || size.width < kNarrowWidth || kitArtFor(size).isLarge;
    final name = short ? '$measure' : data.measureLabel(measure);
    final label = cachedLabel(
      name,
      data.kit.labelStyle.copyWith(fontWeight: FontWeight.w700),
      compact ? 12 : 15,
      palette.text,
    );
    // The first measure waits on the hit line, where the surface ends: its name
    // stands just above.
    final top = math.min(
      right.dy - label.height / 2,
      hitLineY(size) - label.height - 2,
    );
    label.paint(canvas, Offset(right.dx - label.width, top));
  }

  @override
  bool shouldRepaint(DrumSurfacePainter old) => true;
}

/// One stroke of a hand, or of the foot on the hi-hat.
typedef DrumStroke = ({
  double inMs,
  double light,
  bool cymbal,
  bool open,
  bool foot,
  double past,
});

/// The cross that marks a stroke on a cymbal, as on the staff.
void paintCymbalMark(
  Canvas canvas,
  Offset centre,
  double dx,
  double dy,
  Paint paint,
) {
  canvas
    ..drawLine(centre + Offset(-dx, -dy), centre + Offset(dx, dy), paint)
    ..drawLine(centre + Offset(-dx, dy), centre + Offset(dx, -dy), paint);
}
