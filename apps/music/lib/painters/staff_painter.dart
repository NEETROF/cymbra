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

import '../src/rust/api/musicxml.dart' show HeadClass, TimeSignature;
import '../state/drum_kit.dart' show isFootNote, spansMultipleVoices;
import '../state/note_density_core.dart';
import '../state/note_ornament.dart';
import '../state/player_data.dart';
import 'beam_groups.dart';
import 'drum_staff.dart';
import 'label_cache.dart';
import 'notation_palette.dart';
import 'ornament_sign.dart';
import 'partition_spacing.dart';
import 'smufl.dart';
import 'staff_hit_index.dart';

/// "Standard staff" rendering synchronized to time, like the waterfall.
///
/// The staff (5 lines) stays fixed; the notes and measure bars scroll
/// horizontally from right to left based on [elapsedMs]. A vertical playhead
/// line marks the current instant: only the note aligned on it is highlighted —
/// green if it's correctly played, teal if it's expected.
class StaffPainter extends CustomPainter {
  final List<TimedNote> notes;

  /// Rests to engrave on the staff (render-only; never played or scored). Placed
  /// by time like the notes, routed to their staff.
  final List<TimedRest> rests;

  /// Tie continuations to engrave on the staff (render-only; never played or
  /// scored): the `tie stop` notes whose durations were merged into their
  /// chain's first note in [notes]. Drawn exactly like notes — head, stem/beam,
  /// dots — plus the tie arc back to the engraved note each one prolongs
  /// ([TimedNote.tieFromMs]), so the notation stays as written instead of
  /// leaving the prolonged measures empty.
  final List<TimedNote> tieContinuations;

  final double elapsedMs;
  final Set<int> activeNotes;

  /// Tempo, to place the measure bars when [measureStartMs] is empty.
  final int bpm;

  /// End of the song (ms), to bound the measure bars.
  final double songEndMs;

  /// Key signature (fifths) and time signature of the loaded piece, drawn as the
  /// armature + meter at the head of the system. [keyFifths] is the fallback when
  /// no per-measure data is supplied; [measureKeyFifths] (aligned with
  /// [measureStartMs]) lets the head show the armure in force at the playhead, so
  /// a mid-piece modulation is reflected as the score scrolls past it.
  final int keyFifths;
  final List<int> measureKeyFifths;

  /// Time signature in force during each measure, aligned with
  /// [measureStartMs]: the head shows the metre at the playhead. Empty falls
  /// back to [beats]/[beatType].
  final List<TimeSignature> measureTimes;
  final int beats;
  final int beatType;

  /// Absolute start time (ms) of each measure, in order — the same table that
  /// places the notes, so the bar lines land exactly on the real measure
  /// boundaries (any time signature). Empty for the demo score, which falls back
  /// to a meter-derived spacing. With repeats these are **played slots** (a
  /// repeated written measure appears once per pass).
  final List<int> measureStartMs;

  /// Repeat notation per played slot (repeat barlines, volta label, `%`,
  /// segno/coda), aligned with [measureStartMs]. Empty = nothing to decorate.
  final List<MeasureDecor> measureDecors;

  /// The written measure each played slot performs, aligned with
  /// [measureStartMs]; empty = identity. Taps on the measure band (the range
  /// picker) resolve **written** measures through it, so picking bars works on
  /// an unrolled timeline.
  final List<int> writtenMeasureOf;

  /// Optional replay overlay: a ring colour per note **index** (into [notes]) to
  /// mark where the player made a mistake, drawn in place on the staff. Empty in
  /// normal playback; populated by the mistake replay.
  final Map<int, Color> mistakeColors;

  /// Visible time window (ms) to the right of the playhead. A larger window fits
  /// more of the score across the same width — smaller, denser notation (used by
  /// the in-card rating preview). Defaults to [_defaultLookAheadMs] (the player's
  /// original 4 s window), so the player is unaffected.
  final double lookAheadMs;

  /// The score's tightest characteristic note spacing (ms), from
  /// [onsetGapMs] — when supplied, [lookAheadMs] is **narrowed** until that
  /// spacing engraves at least [minOnsetSpaces] wide, so a dense piece is not
  /// crushed into the same window as a slow one (see
  /// [densityCappedLookAheadMs]). `null` disables the cap and keeps
  /// [lookAheadMs] verbatim, which is what the fixed-scale previews want.
  final double? onsetGapMs;

  /// The scrolling speed (logical pixels per ms of score) a dense piece is
  /// brought down to, with smaller and closer notes, as far as they stay
  /// readable: past it the eye that follows them sees them blurred. `null`
  /// keeps the size and the spacing whatever the speed.
  final double? calmSpeed;

  /// The score's typical measure duration (ms), from [medianMeasureMs] — when
  /// supplied, [lookAheadMs] is also narrowed so no more than
  /// [kMaxVisibleMeasures] measures sit ahead of the playhead. Independent of
  /// [onsetGapMs]: spacing keeps glyphs apart, this bounds how much score the
  /// reader faces. `null` disables it, like [onsetGapMs].
  final double? measureMs;

  /// Multiplier on the staff size (and therefore the note glyphs, stems, clefs
  /// and armature — everything derives from the staff line gap). `1.0` is the
  /// player's size; the in-card preview uses a smaller value to shrink the
  /// notation without changing the horizontal note spacing (that is [lookAheadMs]).
  final double noteScale;

  const StaffPainter({
    required this.notes,
    required this.elapsedMs,
    required this.activeNotes,
    required this.bpm,
    required this.songEndMs,
    this.rests = const [],
    this.tieContinuations = const [],
    this.keyFifths = 0,
    this.measureKeyFifths = const [],
    this.measureTimes = const [],
    this.beats = 4,
    this.beatType = 4,
    this.measureStartMs = const [],
    this.measureDecors = const [],
    this.writtenMeasureOf = const [],
    this.mistakeColors = const {},
    this.lookAheadMs = defaultLookAheadMs,
    this.onsetGapMs,
    this.calmSpeed,
    this.measureMs,
    this.noteScale = 1.0,
    this.palette = NotationPalette.dark,
    this.hitIndex,
    this.practiceRange,
    this.measureHits,
    this.showPlayhead = true,
    this.timeOriginFraction = 0.25,
    this.headColor,
    this.drums,
    this.foot = 0,
  });

  /// Colour of the clef, the key and the time signature at the head of the
  /// system. Null keeps them as quiet as the staff lines.
  final Color? headColor;

  /// The names and the count of a drum part, on the sheet of the player. The
  /// staff is then laid out as drawn for the drums.
  final DrumStaff? drums;

  /// Where `elapsedMs` lands across the width, as a fraction. The player keeps
  /// the playhead at a quarter so past notes stay visible to its left; a static
  /// ribbon wants the music to start right after the clef instead, so it passes
  /// a small value — otherwise a wide canvas leaves a quarter of it blank before
  /// the first note.
  final double timeOriginFraction;

  /// The active practice measure range, tinted across the system (change:
  /// add-measure-range-practice). Null for a full run — nothing is tinted.
  final ({int start, int end})? practiceRange;

  /// Sink filled during [paint] with each measure's on-screen rectangle, so a
  /// horizontal range picker can hit-test a tap back to a bar. Requires
  /// [measureStartMs]; null (the default) disables the collection entirely.
  final List<({int measure, Rect rect})>? measureHits;

  /// Whether the playback line is drawn. The range picker is not playing
  /// anything, so it turns the line off rather than implying a playhead.
  final bool showPlayhead;

  /// Height kept free of music at the bottom, for what is written there.
  final double foot;

  /// Colour set (dark surface or paper) the staff is drawn with.
  final NotationPalette palette;

  /// Optional side channel (change: add-notation-help, D1): when supplied, each
  /// drawn symbol records its on-screen rect + [SymbolDescriptor] into it, so a
  /// long-press can be resolved to the symbol under the finger. It is cleared and
  /// refilled every [paint] and **never** affects what is drawn — a null index
  /// leaves rendering byte-identical.
  final StaffHitIndex? hitIndex;

  /// Vertical placement of the grand staff: the treble/bass block is centred
  /// in [height] with the inter-staff gap **clamped between 2 and 8 line
  /// gaps** — enough air for the between-hands ledger notes, never the
  /// pinned-to-the-edges void a tall window used to produce. The clamp floor
  /// mirrors the fit budget of [staffLineGap], so on short heights this
  /// degrades exactly as before.
  ///
  /// [aboveNeeded] / [belowNeeded] are how far the piece's outermost heads reach
  /// past the system. When the default place would cut them, the air between the
  /// staves gives way, down to [_minOutwardAir] line gaps.
  static ({double trebleBottom, double bassBottom}) grandStaffLayout({
    required double height,
    required double lineGap,
    required double stemClearance,
    double aboveNeeded = 0,
    double belowNeeded = 0,
  }) {
    var gap = (height - 2 * stemClearance - 8 * lineGap).clamp(
      2 * lineGap,
      8 * lineGap,
    );
    var blockHeight = 8 * lineGap + gap;
    var top = math.max((height - blockHeight) / 2, stemClearance);
    if (aboveNeeded > top || belowNeeded > height - top - blockHeight) {
      final above = math.max(stemClearance, aboveNeeded);
      final below = math.max(stemClearance, belowNeeded);
      gap = (height - above - below - 8 * lineGap).clamp(
        math.min(gap, _minOutwardAir * lineGap),
        gap,
      );
      blockHeight = 8 * lineGap + gap;
      final free = height - blockHeight;
      // Still too tight: both sides lose in proportion to what they need.
      top = free >= above + below
          ? above + (free - above - below) / 2
          : free * above / (above + below);
    }
    return (trebleBottom: top + 4 * lineGap, bassBottom: top + blockHeight);
  }

  /// Least air (line gaps) kept between the staves to make room for heads far
  /// above or below the system.
  static const double _minOutwardAir = 3;

  /// Staff line gap for a render area [height]: proportional within the usual
  /// 8–12 px band (12 = the Partition's staff space, so both notation
  /// modes read at the same size), **capped so the engraving always fits** — a grand staff
  /// needs ~19.2 gaps of vertical budget (two 4-gap staves, stem/beam clearance
  /// above and below, and at least two gaps of air between the hands), a lone
  /// staff ~12. Without the cap a short window kept the 8 px floor and the
  /// two staves collided. The 3 px hard floor is the readability minimum the
  /// glyphs can shrink to. `noteScale` applies after the clamps so the in-card
  /// preview can deliberately go smaller.
  ///
  /// [spacesAbove] / [spacesBelow] are how far (line gaps) the piece's heads
  /// reach past the system: beyond the stem clearance the staff shrinks, down to
  /// [_widestShrink] of its size, rather than cut them.
  static double staffLineGap({
    required double height,
    required bool twoStaff,
    double noteScale = 1.0,
    double spacesAbove = 0,
    double spacesBelow = 0,
    bool filling = false,
    double foot = 0,
  }) {
    if (filling) {
      final above = math.max(spacesAbove, _drawnTop);
      final below = math.max(spacesBelow, _stemClearance);
      final drawn =
          (height / (twoStaff ? _drawnSystem : _drawnLoneStaff)).clamp(
            3.0,
            _largestSpace,
          ) *
          noteScale;
      final tightest = (twoStaff ? 8 + _minOutwardAir : 4) + above + below;
      final fitting = (height - foot) / tightest;
      // Above a foot the staff shrinks as much as it must: nothing may go under
      // what is written there.
      return math.min(
        drawn,
        foot > 0 ? fitting : math.max(fitting, drawn * _widestShrink),
      );
    }
    final proportional = (height * (twoStaff ? 0.055 : 0.10)).clamp(
      8.0,
      _partitionStaffSpace,
    );
    final fitCap = height / (twoStaff ? 19.2 : 12.0);
    final usual =
        math.min(proportional, fitCap).clamp(3.0, _partitionStaffSpace) *
        noteScale;
    if (math.max(spacesAbove, spacesBelow) <= _stemClearance) return usual;
    final budget =
        (twoStaff ? 8 + _minOutwardAir : 4) +
        math.max(spacesAbove, _stemClearance) +
        math.max(spacesBelow, _stemClearance);
    return math.min(usual, math.max(height / budget, usual * _widestShrink));
  }

  /// Height of the sheet in line gaps, as drawn: a grand staff, a lone staff.
  static const double _drawnSystem = 32.7;
  static const double _drawnLoneStaff = 24;

  /// Line gaps between the top of the sheet and the first line, as drawn.
  static const double _drawnTop = 5.33;

  /// The part of the sheet over its foot. The staff is placed in it whether
  /// something is written there or not, so that it stays still when the piece
  /// starts.
  static const double _aboveFoot = .85;

  /// The staff stops growing there, on a tall window.
  static const double _largestSpace = 20;

  /// Room (line gaps) reserved above and below the system for stems and beams.
  static const double _stemClearance = 4.6;

  /// How small a piece reaching far past the system may make the staff, as a
  /// part of its usual size.
  static const double _widestShrink = 0.75;

  /// The engraved Partition's staff space (its `_s` at the medium score size):
  /// the Portée settles at exactly this size on comfortable viewports, so the
  /// two notation modes engrave at the same scale — the score-size setting then
  /// multiplies both identically via [noteScale].
  static const double _partitionStaffSpace = 12.0;

  /// Default visible time window to the right of the playhead. The score-size
  /// setting divides it by its factor so bigger notes get matching spacing, and
  /// [onsetGapMs] narrows it further on dense scores — this is the *widest* the
  /// window ever gets, not the window itself.
  static const double defaultLookAheadMs = 4000;

  /// The same on the sheet of the player, as drawn: about two measures.
  static const double sheetLookAheadMs = 6000;

  /// Gap (staff spaces) between an accidental's left edge and its notehead's,
  /// the offset the accidental is engraved at. Feeds [minOnsetSpaces].
  static const double _accidentalOffset = 1.5;

  /// Least gap (staff spaces) between a bar line and the downbeat it precedes.
  static const double _barGap = 1.25;

  /// Narrowest advance (staff spaces) between two consecutive onsets on one
  /// staff that this painter can still engrave legibly — the density budget
  /// [densityCappedLookAheadMs] sizes the look-ahead window against.
  ///
  /// Read off what the painter actually draws, for the worst ordinary case (a
  /// note whose neighbour carries an accidental): half of the left head, then
  /// the right note's accidental, which reaches [_accidentalOffset] plus half a
  /// head to the left of its own centre. ≈ 2.68 spaces.
  ///
  /// Deliberately wider than the engraved Partition's `MIN_COL` (22 px at its
  /// 12 px staff space ≈ 1.83 spaces, `crates/musicxml-core/src/lib.rs`): the
  /// Partition wraps to a handful of measures per line and is read standing
  /// still, while the Portée puts one unbroken line in front of a player
  /// sight-reading it as it moves. Same glyphs, less time to decode them.
  static const double minOnsetSpaces =
      Smufl.noteheadWidth / 2 + _accidentalOffset + Smufl.noteheadWidth / 2;

  /// The same when the notes are brought closer to slow the staff down: the
  /// narrowest column of the engraved Partition.
  static const double _closestOnsetSpaces = 1.83;

  /// The [calmSpeed] of the player: three pixels from one image to the next on
  /// a screen that shows sixty in a second.
  static const double playerCalmSpeed = .18;

  @override
  void paint(Canvas canvas, Size size) {
    // Refill the hit index from scratch every frame so it always matches what is
    // currently on screen (side channel; no effect on drawing).
    final hits = hitIndex?..clear();
    // What has gone behind the clef is no longer seen, so it does not answer.
    var seenFrom = double.negativeInfinity;
    void record(Rect r, SymbolDescriptor d) {
      if (r.right > seenFrom) hits?.add(r, d);
    }

    if (notes.isEmpty && rests.isEmpty) return;

    // The drawn sheet has narrow margins and its clef inside the lines.
    final margin = palette.crafted ? math.min(24.0, size.width * 0.017) : 48.0;
    // A grand staff needs both hands present in the (already hand-filtered)
    // notes/rests; when a single hand is shown only its staff is drawn and
    // recentred.
    final piece = _pieceOf();
    final hasTreble = piece.treble || rests.any((r) => r.staff == 1);
    final hasBass = piece.bass || rests.any((r) => r.staff >= 2);
    final twoStaff = hasTreble && hasBass;
    // The kept staff when a single hand is shown: its clef/armature are drawn on
    // the lone staff (bass when only staff 2+ remains, else treble).
    final soloStaff = !twoStaff && hasBass ? 2 : 1;
    // Percussion routing (change: add-drum-notation-render): a percussion
    // document's derived notes all carry the percussion clef, so the staff
    // engraves the percussion rules — no armature, written positions, x-form
    // cymbal heads, voice-keyed stems/rests and hands/feet colours.
    final isPercussion = piece.percussion;
    final percMultiVoice = piece.multiVoice;
    // The staff line gap sizes ALL notation (notes, stems, glyphs, armature).
    final reach = piece.reaches.putIfAbsent((
      twoStaff,
      palette.crafted,
    ), () => _reachPastSystem(twoStaff: twoStaff));
    final drums = isPercussion ? this.drums : null;
    var lineGap = drums != null
        ? _drumSpace(
            size.height,
            compact: drums.compact,
            room: size.height - foot,
          )
        : staffLineGap(
            height: size.height,
            twoStaff: twoStaff,
            noteScale: noteScale,
            spacesAbove: reach.above,
            spacesBelow: reach.below,
            filling: palette.crafted,
            foot: foot,
          );
    final drawnGap = lineGap;
    final calm = drums == null ? calmSpeed : null;
    final gapMs = onsetGapMs;
    if (calm != null && gapMs != null) {
      lineGap = math.min(
        lineGap,
        math.max(
          calm * gapMs / _closestOnsetSpaces,
          _partitionStaffSpace * noteScale,
        ),
      );
    }
    final stepGap = lineGap / 2;

    // Time origin: the player pins the playhead at the left quarter and time
    // advances toward the left; a static ribbon pushes it hard left so the whole
    // piece gets the width.
    final staffLeft = drums == null
        ? margin
        : (drums.compact ? 14.0 : 26.0) +
              drums.widthOf(palette, drums.nameSize) +
              (drums.compact ? 14 : 28);
    double playLineX;
    // Room for the head of the staff, before the first beat in view.
    final start = staffLeft + 5.8 * lineGap;
    if (drums == null) {
      playLineX = size.width * timeOriginFraction;
    } else {
      // One beat already played, then the beats to come.
      playLineX =
          start +
          (size.width - margin - start) *
              drums.beatMs /
              (drums.beatMs + lookAheadMs);
    }
    final trackPx = size.width - playLineX - margin;
    // The window the notes are spread over: the caller's, narrowed by the
    // score's own density and by its measure length, so a fast 3/8 does not
    // engrave five cramped measures where a slow 4/2 gets one. Both bounds are
    // constants of the piece, so the scroll speed stays linear.
    var window = densityCappedLookAheadMs(
      requestedMs: lookAheadMs,
      trackPx: trackPx,
      lineGap: lineGap,
      minSpaces: minOnsetSpaces,
      gapMs: onsetGapMs,
      measureMs: measureMs,
    );
    if (calm != null) {
      // More of the piece in view, as long as its notes keep apart.
      final calmMs = trackPx / calm;
      final closestMs = gapMs == null
          ? calmMs
          : trackPx * gapMs / (_closestOnsetSpaces * lineGap);
      window = math.max(window, math.min(calmMs, closestMs));
    }
    final pxPerMs = trackPx / window;
    // A narrowed window spreads the beats: the one already played still starts
    // after the head.
    if (drums != null) playLineX = start + drums.beatMs * pxPerMs;
    double xForTime(double tMs) => playLineX + (tMs - elapsedMs) * pxPerMs;
    final now = elapsedMs;
    final line = playLineX;
    hitIndex?.timeAt = (x) => now + (x - line) / pxPerMs;

    // Vertical placement of the staff/staves. Stems follow the notation, so a
    // note can carry its stem and beam either above or below its head: reserve
    // the same clearance on both sides of the system (~3.9·lineGap of stem/beam
    // plus a little ledger room). Otherwise notes near the top or bottom clip
    // against the render area — visible on short phone-landscape viewports,
    // where the proportional margin alone is too small.
    final stemClearance = lineGap * _stemClearance;
    final double trebleBottom;
    final double? bassBottom;
    if (twoStaff) {
      // As drawn, the music stands at the top of the sheet: the switches of the
      // hands are under it. It uses the rest when it reaches far.
      // Made smaller to be calmer, it stands in the middle instead.
      final wanted = lineGap < drawnGap
          ? size.height * _aboveFoot
          : math.max(_drawnTop, reach.above) * lineGap +
                16 * lineGap +
                math.max(_stemClearance, reach.below) * lineGap;
      final layout = grandStaffLayout(
        height: palette.crafted
            ? math.min(wanted, size.height - foot)
            : size.height,
        lineGap: lineGap,
        stemClearance: stemClearance,
        aboveNeeded: palette.crafted
            ? math.max(_drawnTop, reach.above) * lineGap
            : reach.above * lineGap,
        belowNeeded: reach.below * lineGap,
      );
      trebleBottom = layout.trebleBottom;
      bassBottom = layout.bassBottom;
    } else if (drums != null) {
      // As drawn, unless the count would go under what is at the foot.
      trebleBottom = math.min(
        size.height / 2 + 2.3 * lineGap,
        size.height - foot - _drumsBelow * lineGap,
      );
      bassBottom = null;
    } else {
      // Centre the lone staff, but guarantee the stem clearance above its top
      // line and below its bottom line so extreme notes stay visible on short
      // viewports. The top constraint wins when both cannot be met.
      // Clearance above and below the staff.
      final lowest =
          math.max(stemClearance, reach.above * lineGap) + 4 * lineGap;
      final highest =
          size.height - foot - math.max(stemClearance, reach.below * lineGap);
      final centred = size.height / 2 + 2 * lineGap;
      trebleBottom = highest > lowest
          ? centred.clamp(lowest, highest)
          : math.max(centred, lowest);
      bassBottom = null;
    }

    final linePaint = Paint()
      ..color = palette.crafted
          ? palette.staffLine
          : palette.staffLine.withValues(alpha: 0.45)
      ..strokeWidth = 1.2;
    final barPaint = Paint()
      ..color = palette.crafted
          ? palette.barLine
          : palette.ink.withValues(alpha: 0.5)
      ..strokeWidth = 1.6;

    // The band under the music being played, behind everything else.
    if (palette.crafted && showPlayhead) {
      canvas.drawRRect(
        RRect.fromLTRBR(
          playLineX - (drums == null ? 1.25 : 0.95) * lineGap,
          trebleBottom - (drums == null ? 7.83 : 9.6) * lineGap,
          playLineX + (drums == null ? 1.25 : 0.95) * lineGap,
          (bassBottom ?? trebleBottom) + (drums == null ? 2.8 : 5) * lineGap,
          Radius.circular((drums == null ? 0.75 : 0.5) * lineGap),
        ),
        Paint()..color = palette.accent.withValues(alpha: 0.15),
      );
    }

    // 1) Staff lines (treble, and bass for a grand staff).
    _drawStaffLines(
      canvas,
      trebleBottom,
      margin,
      size.width,
      lineGap,
      linePaint,
      left: staffLeft,
    );
    drums?.paintNames(
      canvas,
      palette,
      yOf: (diatonic) =>
          trebleBottom -
          (diatonic - _clefBottomDiatonic('percussion', 2)) * stepGap,
      left: drums.compact ? 14 : 26,
      size: drums.nameSize,
    );
    if (bassBottom != null) {
      _drawStaffLines(
        canvas,
        bassBottom,
        margin,
        size.width,
        lineGap,
        linePaint,
      );
    }

    final systemTop = trebleBottom - 4 * lineGap;
    final systemBottom = bassBottom ?? trebleBottom;

    // Clefs (SMuFL glyphs) at the head of the system — the clef in effect at
    // the playhead, so a mid-piece clef change is reflected as you scroll. On a
    // collapsed single staff the lone staff carries the kept hand's clef.
    final topStaff = twoStaff ? 1 : soloStaff;
    final headX = drums != null
        ? staffLeft + 4
        : palette.crafted
        ? margin + lineGap * 0.33
        : 6.0;
    final headColor =
        this.headColor ?? (palette.crafted ? palette.ink : palette.staffLine);
    final trebleClef = _clefAtPlayhead(topStaff);
    Smufl.draw(
      canvas,
      Smufl.clef(trebleClef.$1),
      headX,
      _clefBaselineY(trebleClef.$1, trebleClef.$2, trebleBottom, lineGap),
      lineGap,
      headColor,
    );
    record(
      Rect.fromLTWH(
        headX - 4,
        trebleBottom - 5.2 * lineGap,
        lineGap * 3.4,
        lineGap * 7,
      ),
      SymbolDescriptor.clef(sign: trebleClef.$1),
    );
    if (bassBottom != null) {
      final bassClef = _clefAtPlayhead(2);
      Smufl.draw(
        canvas,
        Smufl.clef(bassClef.$1),
        headX,
        _clefBaselineY(bassClef.$1, bassClef.$2, bassBottom, lineGap),
        lineGap,
        headColor,
      );
      record(
        Rect.fromLTWH(
          headX - 4,
          bassBottom - 4.6 * lineGap,
          lineGap * 3.4,
          lineGap * 5,
        ),
        SymbolDescriptor.clef(sign: bassClef.$1),
      );
    }

    // Key signature (armature) + time signature at the head of the system. The
    // armure reflects the key at the playhead, so a mid-piece modulation appears
    // as you scroll past it (like the clef above).
    // No armature on a percussion staff — and no modulation redraw either
    // (change: add-drum-notation-render): an unpitched part has no tonality,
    // so a declared `fifths` value is an exporter leftover, never engraved.
    final headKey = isPercussion ? 0 : _keyFifthsAtPlayhead();
    var hx =
        headX +
        lineGap *
            (drums != null
                ? 2
                : palette.crafted
                ? 3.2
                : 2.8);
    final keyW = Smufl.drawKeySignature(
      canvas,
      hx,
      trebleBottom,
      lineGap,
      headKey,
      topStaff >= 2, // bass-clef placement when the lone staff is the left hand
      headColor,
    );
    if (bassBottom != null) {
      Smufl.drawKeySignature(
        canvas,
        hx,
        bassBottom,
        lineGap,
        headKey,
        true,
        headColor,
      );
    }
    if (keyW > 0) {
      record(
        Rect.fromLTWH(
          hx,
          systemTop - lineGap,
          keyW,
          systemBottom - systemTop + 2 * lineGap,
        ),
        SymbolDescriptor.keySignature(fifths: headKey),
      );
    }
    hx += keyW;
    final (headBeats, headBeatType) = _timeAtPlayhead();
    final timeW = Smufl.drawTimeSignature(
      canvas,
      hx,
      trebleBottom,
      lineGap,
      headBeats,
      headBeatType,
      headColor,
    );
    record(
      Rect.fromLTWH(
        hx,
        systemTop - lineGap,
        timeW,
        systemBottom - systemTop + 2 * lineGap,
      ),
      SymbolDescriptor.timeSignature(beats: headBeats, beatType: headBeatType),
    );
    if (bassBottom != null) {
      Smufl.drawTimeSignature(
        canvas,
        hx,
        bassBottom,
        lineGap,
        headBeats,
        headBeatType,
        headColor,
      );
    }
    // Right edge of the fixed head (clef + armature + metre). The scrolling
    // glyphs (bar lines, notes, rests, beams) are kept to the right of this so
    // they slide UNDER the head as they travel left, instead of drawing on top of
    // the clef/armature.
    final headEnd = hx + timeW + lineGap * 0.4;

    // Vertical position of a note on its staff.
    double noteY(TimedNote n) {
      final isBass = bassBottom != null && n.staff >= 2;
      final base = isBass ? bassBottom : trebleBottom;
      // Position by the clef in effect for this note (not its staff index), and
      // by the note's *written* staff step when known (so an A♭ sits on the A
      // line like the engraved Partition), falling back to the MIDI number for
      // MIDI-only sources (demo/replay). A percussion note NEVER falls back to
      // the MIDI slot: its number is a General MIDI sound identity, not a
      // position — the written placement is always present (an empty
      // <unpitched/> resolved to the middle line at parse time), and the
      // middle line stands in should it ever be missing.
      final bottom = _clefBottomDiatonic(n.clefSign, n.clefLine);
      final dia = n.clefSign == 'percussion'
          ? (n.diatonic ?? _midlineDiatonic)
          : (n.diatonic ?? _diatonic(n.pitch));
      return base - (dia - bottom) * stepGap;
    }

    // Stem direction for a note: the one the notation engraves when it carries
    // it, else the engraving default (heads below the middle line stem up).
    // Same rule as the Partition view, so both render a run of eighths alike.
    bool stemUpOf(TimedNote n) {
      final carried = n.stemUp;
      if (carried != null) return carried;
      // Percussion default: voice 1 (hands) stems up, voice 2 (feet) down —
      // the drum-notation convention the hands/feet split is keyed to.
      if (n.clefSign == 'percussion') return n.voice < 2;
      final isBass = bassBottom != null && n.staff >= 2;
      final base = isBass ? bassBottom : trebleBottom;
      return noteY(n) >= base - 2 * lineGap;
    }

    // Everything engraved as a note: the playable notes plus the render-only
    // tie continuations, merged by onset (both lists arrive start-sorted) so
    // beam groups keep their engraved member order — a continuation can open a
    // beam group whose remaining members are playable (e.g. an eighth tied from
    // the previous measure beamed with the sixteenths that follow it).
    final drawNotes = piece.drawn;

    // Beam groups carried from the notation. Members get a beam instead of
    // individual flags.
    final beamGroups = piece.beamGroups;
    final beamed = piece.beamed;

    // Where the notation puts ink, so that rests, bar lines and brackets keep
    // clear of it. Abscissas are times scaled to pixels, not screen positions:
    // what is worked out here must not change while the staff scrolls.
    double inkX(num t) => t * pxPerMs;
    final headHalfWidth = Smufl.noteheadWidth * lineGap / 2;

    Iterable<TimedNote> notesBetween(num fromMs, num toMs) sync* {
      for (var i = _firstFrom(drawNotes, fromMs); i < drawNotes.length; i++) {
        if (drawNotes[i].startMs >= toMs) return;
        yield drawNotes[i];
      }
    }

    // A chord has one stem, through every head struck with the note that carries
    // it: from [tail], the head farthest from the beam or flag, past [tip].
    ({double tail, double tip}) stemOf(TimedNote n) {
      var low = noteY(n), high = low;
      for (final o in notesBetween(n.startMs, n.startMs + 1)) {
        if (o.voice != n.voice ||
            o.staff != n.staff ||
            o.isGrace != n.isGrace ||
            (drums == null && !o.isChord)) {
          continue;
        }
        low = math.max(low, noteY(o));
        high = math.min(high, noteY(o));
      }
      return stemUpOf(n) ? (tail: low, tip: high) : (tail: high, tip: low);
    }

    double beamYOf(List<TimedNote> group) {
      final pts = [for (final n in group) Offset(0, stemOf(n).tip)];
      final knee = group.any((n) => n.staff != group.first.staff)
          ? kneeBeamY(pts, group.map(stemUpOf).toList(), lineGap)
          : null;
      if (knee != null) return knee;
      return stemUpOf(group.first)
          ? pts.map((p) => p.dy).reduce(math.min) - lineGap * _stemLen
          : pts.map((p) => p.dy).reduce(math.max) + lineGap * _stemLen;
    }

    List<Rect> inkBetween(num fromMs, num toMs, {int? staff}) {
      final rects = <Rect>[];
      void stem(TimedNote n, double tipY, {double flag = 0}) {
        final x =
            inkX(n.startMs) + (stemUpOf(n) ? headHalfWidth : -headHalfWidth);
        final y = stemOf(n).tail;
        rects.add(
          Rect.fromLTRB(
            x - lineGap * 0.1,
            math.min(y, tipY),
            x + lineGap * (0.1 + flag),
            math.max(y, tipY),
          ),
        );
      }

      for (final n in notesBetween(fromMs, toMs)) {
        if (staff != null && n.staff != staff) continue;
        final x = inkX(n.startMs);
        final y = noteY(n);
        rects.add(
          Rect.fromLTRB(
            x - headHalfWidth,
            y - lineGap / 2,
            x + headHalfWidth,
            y + lineGap / 2,
          ),
        );
        if (n.accidental != null) {
          rects.add(
            Rect.fromLTWH(
              x - headHalfWidth - lineGap * _accidentalOffset,
              y - lineGap * 1.4,
              lineGap * 1.3,
              lineGap * 2.8,
            ),
          );
        }
        final head = _headGlyph(n);
        if (!beamed.contains(n) &&
            !n.isChord &&
            head != Smufl.noteheadWhole &&
            head != Smufl.noteheadXWhole) {
          final flags = _flagsOf(n);
          stem(
            n,
            stemOf(n).tip +
                (stemUpOf(n) ? -1 : 1) *
                    lineGap *
                    (_stemLen + Smufl.flagOvershoot(flags)),
            flag: flags > 0 ? 1.1 : 0,
          );
        }
      }
      for (final group in beamGroups) {
        if (group.first.startMs >= toMs) continue;
        if (group.length < 2 || group.last.startMs < fromMs) continue;
        if (staff != null && group.every((n) => n.staff != staff)) continue;
        final y = beamYOf(group);
        for (final n in group) {
          stem(n, y);
        }
        final toHeads = noteY(group.first) > y ? 1 : -1;
        final beams = _mostBeams(group);
        final inner = beams >= 2
            ? y + toHeads * lineGap * (beamDepth(beams) + 0.5)
            : y;
        rects.add(
          Rect.fromLTRB(
            inkX(group.first.startMs) - headHalfWidth,
            math.min(y, inner) - lineGap * 0.25,
            inkX(group.last.startMs) + headHalfWidth,
            math.max(y, inner) + lineGap * 0.25,
          ),
        );
      }
      return rects;
    }

    // How far (staff spaces) the bar opening each slot stands before its
    // downbeat: enough for its repeat dots and for the downbeat's accidentals,
    // as long as the previous onset leaves the room.
    final barGaps = <int, double>{};
    double barGapOf(int slot) => barGaps.putIfAbsent(slot, () {
      final start = measureStartMs[slot];
      final reach = _barReach(slot);
      final downbeat = notesBetween(start - 2, start + 2).toList();
      final altered = downbeat.any((n) => n.accidental != null);
      final wanted =
          Smufl.noteheadWidth / 2 +
          (altered ? _accidentalOffset : 0) +
          reach.right +
          0.3;
      if (wanted <= _barGap) return _barGap;
      num? previous;
      final before = _firstFrom(drawNotes, start - 2);
      if (before > 0) previous = drawNotes[before - 1].startMs;
      for (final r in rests) {
        if (r.startMs < start - 2 && r.startMs > (previous ?? -1)) {
          previous = r.startMs;
        }
      }
      if (previous == null) return wanted;
      final clefChanges = downbeat.any((n) {
        for (var i = before - 1; i >= 0; i--) {
          final p = drawNotes[i];
          if (p.staff != n.staff) continue;
          return p.clefSign != n.clefSign || p.clefLine != n.clefLine;
        }
        return false;
      });
      final room =
          (start - previous) * pxPerMs / lineGap -
          Smufl.noteheadWidth / 2 -
          reach.left -
          0.2 -
          (clefChanges ? _clefWidth * _clefChangeScale : 0);
      return math.min(wanted, math.max(_barGap, room));
    });

    // The number of the measure of a slot, and its left edge from the downbeat.
    TextPainter numberOf(int slot) => cachedLabel(
      '${(slot < writtenMeasureOf.length ? writtenMeasureOf[slot] : slot) + 1}',
      palette.words,
      size.width < 900 ? 13 : 17,
      palette.number,
    );
    double numberTop(TextPainter number) =>
        systemTop - 3.33 * lineGap - number.height * 0.8;

    double numberLeft(int slot) => slot == 0 ? 0 : 5 - barGapOf(slot) * lineGap;

    // Where the sign of an ornamented note leaves ink, in the same abscissas.
    final signs = <TimedNote, Rect>{};
    Rect signOf(TimedNote n, OrnamentKind kind) => signs.putIfAbsent(n, () {
      final x = inkX(n.startMs) + _signShift * lineGap;
      final near = 2.5 * lineGap / pxPerMs;
      final slot = _slotOf(n.startMs);
      final number = palette.crafted && drums == null && slot >= 0
          ? numberOf(slot)
          : null;
      final baseline = ornamentBaseline(
        kind,
        x: x,
        headY: noteY(n),
        noteTop: inkBetween(
          n.startMs,
          n.startMs + 1,
          staff: n.staff,
        ).map((ink) => ink.top).reduce(math.min),
        staffTop:
            (bassBottom != null && n.staff >= 2 ? bassBottom : trebleBottom) -
            4 * lineGap,
        around: [
          ...inkBetween(n.startMs - near, n.startMs + near, staff: n.staff),
          if (number != null)
            Rect.fromLTWH(
              inkX(measureStartMs[slot]) + numberLeft(slot),
              numberTop(number),
              number.width,
              number.height * .8,
            ),
        ],
        staffSpace: lineGap,
      );
      return ornamentInk(kind, x, baseline, lineGap);
    });

    // 2) Scrolling measure bars (span the whole system). Drawn at the real
    // measure boundaries from [measureStartMs] (plus the final bar at songEnd) so
    // they match the notes for any time signature. The demo score carries no
    // table, so fall back to a meter-derived spacing (beats × beat-unit), not a
    // hardcoded 4/4.
    //
    // A bar line sits *just left* of the measure's first note — in the gap before
    // the downbeat — so the downbeat (also at the measure-start time) doesn't land
    // on top of its bar. There is no opening bar before the very first measure;
    // the closing bar at songEnd has no downbeat after it, so it is not shifted.
    void drawBar(double t, {double gap = _barGap}) {
      if (t <= 0) return; // no bar before the first measure
      final x = xForTime(t) - gap * lineGap;
      // Clip to the right of the head so a bar line never crosses the clef/armature.
      if (x < headEnd || x > size.width - margin) return;
      canvas.drawLine(Offset(x, systemTop), Offset(x, systemBottom), barPaint);
      record(
        Rect.fromLTRB(
          x - lineGap * 0.4,
          systemTop,
          x + lineGap * 0.4,
          systemBottom,
        ),
        const SymbolDescriptor.barLine(),
      );
    }

    // Measure geometry for the horizontal range picker (change: add-measure-
    // range-practice): each bar's on-screen span, derived from the SAME
    // time→x mapping as the notes, so a tap can never disagree with what is
    // drawn. Also paints the active range's tint under the notation.
    measureHits?.clear();
    if (measureStartMs.isNotEmpty &&
        (measureHits != null || practiceRange != null)) {
      // The same tint as the engraved Partition picker, so both surfaces read
      // as one feature.
      final tint = Paint()..color = palette.practiceWash;
      for (var i = 0; i < measureStartMs.length; i++) {
        final startX = xForTime(measureStartMs[i].toDouble());
        final endT = i + 1 < measureStartMs.length
            ? measureStartMs[i + 1].toDouble()
            : songEndMs;
        final endX = xForTime(endT);
        // Clip to the visible track so the head never absorbs a bar's rect.
        final l = math.max(startX, headEnd);
        final r = math.min(endX, size.width - margin);
        if (r <= l) continue;
        final bounds = Rect.fromLTRB(l, systemTop, r, systemBottom);
        // Taps and the range tint live in WRITTEN measures: on an unrolled
        // timeline each played slot maps back to the bar it performs.
        final written = i < writtenMeasureOf.length ? writtenMeasureOf[i] : i;
        measureHits?.add((measure: written, rect: bounds));
        final range = practiceRange;
        if (range != null && written >= range.start && written <= range.end) {
          canvas.drawRect(bounds, tint);
        }
      }
    }

    if (measureStartMs.isNotEmpty) {
      for (var i = 0; i < measureStartMs.length; i++) {
        // Off-screen bars are not worth measuring.
        final x = xForTime(measureStartMs[i].toDouble());
        if (x < headEnd || x > size.width + 5 * lineGap) continue;
        drawBar(measureStartMs[i].toDouble(), gap: barGapOf(i));
        if (palette.crafted && drums == null) {
          final number = numberOf(i);
          final left = x + numberLeft(i);
          if (left >= headEnd) {
            number.paint(canvas, Offset(left, numberTop(number)));
          }
        }
      }
      drawBar(songEndMs, gap: 0); // closing bar line
      _drawRepeatDecors(
        canvas,
        record,
        xForTime: xForTime,
        barGapOf: (slot) => barGapOf(slot) * lineGap,
        inkBetween: (from, to) => [
          ...inkBetween(from, to),
          for (final n in notesBetween(from, to))
            if (n.ornament case final o?) signOf(n, o.kind),
        ],
        headEnd: headEnd,
        rightEdge: size.width - margin,
        systemTop: systemTop,
        systemBottom: systemBottom,
        lineGap: lineGap,
        trebleBottom: trebleBottom,
        bassBottom: bassBottom,
      );
    } else {
      final bt = beatType == 0 ? 4 : beatType;
      final measureMs = (60000.0 / bpm) * beats * 4 / bt;
      if (measureMs > 0) {
        for (var t = measureMs; t <= songEndMs + measureMs; t += measureMs) {
          drawBar(t);
        }
      }
    }

    // 3) Playhead (playback line) across the whole system. Suppressed by the
    // range picker, which shows the music as a static ribbon and has no
    // playhead to point at.
    if (showPlayhead && !palette.crafted) {
      final playPaint = Paint()
        ..color = palette.accent.withValues(alpha: 0.9)
        ..strokeWidth = 2;
      canvas.drawLine(
        Offset(playLineX, systemTop - lineGap * 1.5),
        Offset(playLineX, systemBottom + lineGap * 1.5),
        playPaint,
      );
    }

    bool visible(double x) =>
        x >= margin - lineGap && x <= size.width - margin + lineGap;

    // Notes are coloured by hand (right = blue, left = amber): brighter at the
    // playhead ("play now"), success green once correctly held. On percussion
    // the same rule reads hands/feet — split by the voice convention with the
    // single-voice GM fallback (`hand-color-coding`) — so a kick at F4 carries
    // the same amber its bar carries in the cascade.
    Color colorFor(TimedNote n) {
      final isLeft = isPercussion
          ? isFootNote(n, multiVoice: percMultiVoice)
          : n.staff >= 2;
      final handColor = isLeft ? palette.handLeft : palette.handRight;
      final atPlayhead =
          n.startMs <= elapsedMs && elapsedMs < n.startMs + n.durationMs;
      if (atPlayhead && activeNotes.contains(n.pitch)) {
        return palette.correct; // well played
      } else if (atPlayhead && !palette.crafted) {
        return Color.lerp(handColor, const Color(0xFFFFFFFF), 0.4)!; // play now
      }
      return handColor; // upcoming, by hand
    }

    // Keep every scrolling glyph to the right of the fixed head, so notes/beams
    // slide under the clef/armature instead of painting over it.
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(headEnd, 0, size.width, size.height));
    seenFrom = headEnd;

    // Clef changes scroll with the music, ahead of the first note they apply
    // to: that note is already placed by its new clef, while the head keeps the
    // clef in force at the playhead.
    for (final (staff, base) in [
      (topStaff, trebleBottom),
      if (bassBottom != null) (2, bassBottom),
    ]) {
      for (final change in _clefChanges(staff, barGapOf)) {
        final noteX = xForTime(change.note.startMs.toDouble());
        final right = noteX - change.clearance * lineGap;
        // Shrink towards the floor when the previous onset is too close.
        final room =
            right -
            xForTime(change.previousMs.toDouble()) -
            Smufl.noteheadWidth * lineGap / 2;
        final clefGap = (room / _clefWidth).clamp(
          lineGap * _minClefChangeScale,
          lineGap * _clefChangeScale,
        );
        final left = right - _clefWidth * clefGap;
        if (right <= headEnd || left > size.width - margin) continue;
        final sign = change.note.clefSign;
        Smufl.draw(
          canvas,
          Smufl.clef(sign),
          left,
          _clefBaselineY(sign, change.note.clefLine, base, lineGap),
          clefGap,
          headColor,
        );
        record(
          Rect.fromLTRB(
            math.max(left, headEnd),
            base - 4.6 * lineGap,
            right,
            base + 0.6 * lineGap,
          ),
          SymbolDescriptor.clef(sign: sign, isChange: true),
        );
      }
    }

    if (drums != null) {
      for (var i = 0; i < measureStartMs.length; i++) {
        final start = measureStartMs[i].toDouble();
        final end = i + 1 < measureStartMs.length
            ? measureStartMs[i + 1].toDouble()
            : songEndMs;
        if (end <= start) continue;
        if (xForTime(end) < headEnd || xForTime(start) > size.width) continue;
        final time = i < measureTimes.length ? measureTimes[i] : null;
        drums.paintCount(
          canvas,
          palette,
          beats: time?.beats ?? beats,
          beatType: time?.beatType ?? beatType,
          baseline: trebleBottom + 4.5 * lineGap,
          xAt: (share) => xForTime(start + share * (end - start)),
          page: false,
          now: elapsedMs >= start && elapsedMs < end
              ? (elapsedMs - start) / (end - start)
              : null,
        );
      }
    }

    // 4) Scrolling notes, routed to their staff. One body for both channels:
    // playable notes (which can carry a replay mistake ring) and the render-only
    // tie continuations (which cannot — the mistake overlay indexes [notes]).
    // The part of a chord's stem between its heads. Gives the head its tip
    // starts from.
    double joinHeads(TimedNote n, double x, double gap, bool up, Color color) {
      final (:tail, :tip) = stemOf(n);
      if (tail != tip) {
        canvas.drawLine(
          _stemAnchor(Offset(x, tail), gap, up),
          _stemAnchor(Offset(x, tip), gap, up),
          Paint()
            ..color = color
            ..strokeWidth = Smufl.stemThickness * gap,
        );
      }
      return tip;
    }

    void drawNoteGlyphs(TimedNote n, {Color? mistake}) {
      var x = xForTime(n.startMs.toDouble());
      if (!visible(x)) return;
      final y = noteY(n);
      final atPlayhead =
          n.startMs <= elapsedMs && elapsedMs < n.startMs + n.durationMs;
      // A note takes the colour of what is played now for as long as it lasts,
      // green while it is held. A drum stroke does not last: the band shows it.
      final color =
          palette.crafted &&
              !isPercussion &&
              atPlayhead &&
              showPlayhead &&
              !activeNotes.contains(n.pitch)
          ? palette.playing
          : colorFor(n);
      // Two heads one step apart do not stand on each other: the upper one goes
      // to the other side of the stem.
      if (drums != null && _touchesHeadBelow(drawNotes, n)) {
        x += Smufl.noteheadWidth * lineGap;
      }

      // Replay: ring the note in its mistake colour, in place on the staff.
      if (mistake != null) {
        canvas.drawCircle(
          Offset(x, y),
          lineGap * 1.6,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5
            ..color = mistake,
        );
      }

      // Grace notes engrave smaller (head, stem and flag), like the Partition.
      final glyphGap = n.isGrace ? lineGap * 0.7 : lineGap;
      final head = _headGlyph(n);
      _drawHead(
        canvas,
        Offset(x, y),
        glyphGap,
        atPlayhead && !palette.crafted,
        color,
        head,
      );
      // The conventional open mark on an open hi-hat stroke (GM 46, the
      // bridged xOpen class): a small circle above the x head, keeping the
      // open/closed distinction readable as it is in the cascade.
      if (n.headClass == HeadClass.xOpen && drums == null) {
        canvas.drawCircle(
          Offset(x, y - lineGap * 1.6),
          lineGap * 0.32,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = Smufl.stemThickness * lineGap * 1.4
            ..color = color,
        );
      }
      record(
        Rect.fromCenter(
          center: Offset(x, y),
          width: Smufl.noteheadWidth * lineGap * 1.5,
          height: lineGap * 1.7,
        ),
        SymbolDescriptor.note(
          pitch: n.pitch,
          diatonic: n.diatonic,
          clefSign: n.clefSign,
          staff: n.staff,
          noteType: n.noteType,
          dots: n.dots,
          isGrace: n.isGrace,
        ),
      );
      // Accidental engraved on this note (sharp/flat/natural…), left of the
      // head like the Partition view — without it a D♯ reads as a plain D.
      final token = n.accidental;
      if (token != null) {
        final glyph = Smufl.accidental(token);
        if (glyph != null) {
          final ax =
              x -
              Smufl.noteheadWidth * lineGap / 2 -
              lineGap * _accidentalOffset;
          Smufl.draw(canvas, glyph, ax, y, lineGap, color);
          record(
            Rect.fromLTWH(ax, y - lineGap * 1.4, lineGap * 1.3, lineGap * 2.6),
            SymbolDescriptor.accidental(token: token),
          );
        }
      }
      // Whole notes carry no stem; others do. Beamed notes get their stem/beam
      // from the group pass, and a chord member shares its principal's stem
      // (drawing its own put a spurious flag next to the principal's beam), so
      // only unbeamed, non-whole, non-chord notes stem here — the same rule the
      // engraved Partition applies.
      if (!beamed.contains(n) &&
          head != Smufl.noteheadWhole &&
          head != Smufl.noteheadXWhole &&
          !n.isChord) {
        final up = stemUpOf(n);
        final stemX = xForTime(n.startMs.toDouble());
        final stemColor = palette.crafted ? palette.stem : color;
        _drawStemFlag(
          canvas,
          Offset(stemX, joinHeads(n, stemX, glyphGap, up, stemColor)),
          glyphGap,
          stemColor,
          _flagsOf(n),
          up,
        );
      }
      if (n.dots > 0) {
        _drawDots(canvas, Offset(x, y), lineGap, n.dots, color);
        record(
          Rect.fromLTWH(
            x + Smufl.noteheadWidth * lineGap / 2,
            y - lineGap * 0.6,
            lineGap * (0.4 + n.dots * 0.5),
            lineGap * 1.2,
          ),
          const SymbolDescriptor.augmentationDot(),
        );
      }
      final isBass = bassBottom != null && n.staff >= 2;
      final base = isBass ? bassBottom : trebleBottom;
      _drawLedgerLines(
        canvas,
        x,
        y,
        base,
        base - 4 * lineGap,
        lineGap,
        linePaint,
      );
      // A note sitting above the top line or below the bottom line carries ledger
      // lines; record the gap between the staff edge and the head so a press on
      // one of those short lines is explained (not swallowed as empty).
      if (y > base + lineGap * 0.5 || y < base - 4 * lineGap - lineGap * 0.5) {
        final edge = y > base ? base : base - 4 * lineGap;
        record(
          Rect.fromLTRB(
            x - lineGap * 1.1,
            math.min(edge, y),
            x + lineGap * 1.1,
            math.max(edge, y),
          ),
          const SymbolDescriptor.ledgerLine(),
        );
      }
    }

    for (var i = 0; i < notes.length; i++) {
      drawNoteGlyphs(notes[i], mistake: mistakeColors[i]);
    }
    // 4a) The engraved tie continuations, drawn identically (their beamed
    // members share the group pass below like everyone else's).
    for (final n in tieContinuations) {
      drawNoteGlyphs(n);
    }

    // 4b) Scrolling rests, routed to their staff and centred on its middle line
    // (two spaces above the bottom line), like the engraved Partition view.
    // In a two-voice percussion slot rests are displaced by voice — voice 1
    // above the middle line, voice 2 below — clear of the other voice's
    // material; single-voice slots keep the midline.
    final multiVoiceSlots = isPercussion
        ? _multiVoiceSlots(drawNotes)
        : const <int>{};
    final restColor = palette.crafted ? palette.ink : palette.staffLine;
    final placedRests = <Rect>[];
    // Where a rest stands, in time. One that fills its measure is in the middle
    // of it, between the two bar lines, and scrolls with them.
    double placeOf(TimedRest r) {
      final slot = r.fillsMeasure ? _slotOf(r.startMs) : -1;
      if (slot < 0) return r.startMs.toDouble();
      final start = measureStartMs[slot].toDouble();
      final last = slot + 1 >= measureStartMs.length;
      final end = last ? songEndMs : measureStartMs[slot + 1].toDouble();
      // Off the screen: spare the search for its bar lines.
      if (xForTime(end) < 0 || xForTime(start) > size.width) return start;
      final gaps = barGapOf(slot) + (last ? 0 : barGapOf(slot + 1));
      return (start + end - gaps * lineGap / pxPerMs) / 2;
    }

    final shownRests = <TimedRest>[];
    final restPlaces = <double>[];
    for (final r in rests) {
      final place = placeOf(r);
      if (!visible(xForTime(place))) continue;
      shownRests.add(r);
      restPlaces.add(place);
    }
    bool sameRest(TimedRest a, TimedRest b) =>
        a.staff == b.staff &&
        a.startMs == b.startMs &&
        a.durationMs == b.durationMs &&
        (a.noteType == b.noteType || (a.fillsMeasure && b.fillsMeasure));
    for (final (i, r) in shownRests.indexed) {
      final place = restPlaces[i];
      final x = xForTime(place);
      final sign = restGlyphOf(
        r.noteType,
        quarters: r.quarters ?? 1,
        fillsMeasure: r.fillsMeasure,
      );
      final isBass = bassBottom != null && r.staff >= 2;
      final base = isBass ? bassBottom : trebleBottom;
      var y = base + (restStand(sign) - 2) * lineGap;
      if (isPercussion) {
        // As drawn, the foot keeps silent without a sign while the hands play.
        if (drums != null &&
            r.voice >= 2 &&
            multiVoiceSlots.contains(_slotOf(r.startMs))) {
          continue;
        }
        if (multiVoiceSlots.contains(_slotOf(r.startMs))) {
          y += r.voice >= 2 ? lineGap : -lineGap;
        }
      } else {
        // Voices resting together share one sign. A voice resting while another
        // one plays leaves it the middle of the staff, as in the Partition.
        if (shownRests.take(i).any((o) => sameRest(o, r))) continue;
        final voices = {
          for (final o in shownRests)
            if (sameRest(o, r)) o.voice,
        };
        final slot = _slotOf(r.startMs);
        final slotStart = slot < 0 ? 0 : measureStartMs[slot];
        final slotEnd = slot >= 0 && slot + 1 < measureStartMs.length
            ? measureStartMs[slot + 1]
            : double.infinity;
        final onStaff = [
          for (final n in notesBetween(slotStart, slotEnd))
            if (n.staff == r.staff && !n.isGrace) n,
        ];
        final glyph = restInk(
          sign,
          Offset(inkX(place), y),
          lineGap,
          dots: r.dots,
        );
        var offset = 0;
        if (onStaff.any(
          (n) =>
              !voices.contains(n.voice) &&
              n.startMs < r.startMs + r.durationMs &&
              r.startMs < n.startMs + n.durationMs,
        )) {
          TimedNote? nearest;
          int distance(TimedNote n) => (n.startMs - r.startMs).abs();
          for (final n in onStaff) {
            if (n.voice != r.voice) continue;
            if (nearest == null || distance(n) < distance(nearest)) nearest = n;
          }
          final up = nearest != null
              ? stemUpOf(nearest)
              : !onStaff.any((n) => n.voice < r.voice);
          final near = 4 * lineGap / pxPerMs;
          offset = clearRestOffset(
            // In the middle of its measure it falls beside a note: more air.
            glyph: r.fillsMeasure ? glyph.inflate(lineGap * .2) : glyph,
            side: up ? RestSide.above : RestSide.below,
            occupied: [
              ...inkBetween(place - near, place + near),
              ...placedRests,
            ],
            staffSpace: lineGap,
          );
        }
        placedRests.add(glyph.translate(0, offset * lineGap));
        y += offset * lineGap;
        // A whole or half rest hangs from, or sits on, a line of its own when it
        // leaves the staff.
        if ((offset + restStand(sign)).abs() > 2 &&
            (sign == Smufl.restWhole || sign == Smufl.restHalf)) {
          canvas.drawLine(
            Offset(x - lineGap, y),
            Offset(x + lineGap, y),
            linePaint,
          );
        }
      }
      Smufl.draw(canvas, sign, x, y, lineGap, restColor, centerX: true);
      record(
        restPressZone(sign, Offset(x, y), lineGap),
        SymbolDescriptor.rest(noteType: r.noteType),
      );
      final dots = drawRestDots(
        canvas,
        sign,
        Offset(x, y),
        lineGap,
        r.dots,
        restColor,
      );
      if (dots != null) record(dots, const SymbolDescriptor.augmentationDot());
    }

    // 5) Beams over (or under) their groups — one straight beam each, on the
    // side the group's stems point to.
    final numbered = <(int, int, int)>{};
    for (final group in beamGroups) {
      if (group.length < 2) {
        if (group.length == 1 &&
            visible(xForTime(group.first.startMs.toDouble()))) {
          final n = group.first;
          final x = xForTime(n.startMs.toDouble());
          final up = stemUpOf(n);
          _drawStemFlag(
            canvas,
            Offset(x, joinHeads(n, x, lineGap, up, colorFor(n))),
            lineGap,
            colorFor(n),
            _flagsOf(n),
            stemUpOf(n),
          );
        }
        continue;
      }
      // Cull only a group wholly past one edge: on a slow passage the beam can
      // cross the whole view while its notes sit on either side of it.
      if (xForTime(group.last.startMs.toDouble()) < margin - lineGap ||
          xForTime(group.first.startMs.toDouble()) >
              size.width - margin + lineGap) {
        continue;
      }
      final pts = [
        for (final n in group)
          Offset(xForTime(n.startMs.toDouble()), stemOf(n).tip),
      ];
      final up = stemUpOf(group.first);
      final ups = group.map(stemUpOf).toList();
      final kneeY = group.any((n) => n.staff != group.first.staff)
          ? kneeBeamY(pts, ups, lineGap)
          : null;
      for (final (i, n) in group.indexed) {
        joinHeads(
          n,
          pts[i].dx,
          lineGap,
          kneeY == null ? up : ups[i],
          palette.crafted
              ? palette.stem
              : palette.staffLine.withValues(alpha: .75),
        );
      }
      _drawBeam(
        canvas,
        pts,
        group,
        lineGap,
        up,
        knee: kneeY == null ? null : (y: kneeY, ups: ups),
      );
      // The beams sit a stem length off the extreme head and stack towards the
      // heads — record their band so a press on a beam is explained.
      final beamY = kneeY ?? beamYOf(group);
      if (palette.crafted) {
        _drawTuplets(canvas, record, pts, group, numbered, beamY, lineGap, up);
      }
      final depth = beamDepth(_mostBeams(group));
      record(
        Rect.fromLTRB(
          pts.first.dx,
          beamY - lineGap * (0.6 + (up ? 0 : depth)),
          pts.last.dx,
          beamY + lineGap * (0.6 + (up ? depth : 0)),
        ),
        const SymbolDescriptor.beam(),
      );
    }

    // The ornament signs, over all that.
    for (final n in notes) {
      final ornament = n.ornament;
      if (ornament == null) continue;
      final x = xForTime(n.startMs.toDouble());
      if (!visible(x)) continue;
      final ink = signOf(n, ornament.kind).translate(x - inkX(n.startMs), 0);
      record(ink, SymbolDescriptor.ornament(ornament: ornament));
      drawOrnament(
        canvas,
        ornament.kind,
        ink.center.dx,
        ink.top + ornamentHeight(ornament.kind) * lineGap,
        lineGap,
        palette.ink,
      );
    }

    // The open hi-hat is marked above its stem.
    if (drums != null) {
      for (final n in drawNotes) {
        if (n.headClass != HeadClass.xOpen) continue;
        final x = xForTime(n.startMs.toDouble());
        if (!visible(x)) continue;
        final group = beamGroups
            .where((g) => g.length > 1 && g.contains(n))
            .firstOrNull;
        // Above everything struck with it, stem included.
        final up = stemUpOf(n);
        final highest = [
          for (final o in notesBetween(n.startMs, n.startMs + 1))
            if (o.voice == n.voice) noteY(o),
        ].reduce(math.min);
        final tip = group != null && up
            ? beamYOf(group)
            : highest -
                  (up ? _stemLen + Smufl.flagOvershoot(_flagsOf(n)) : 0.6) *
                      lineGap;
        final mark = Offset(x, tip - 0.95 * lineGap);
        canvas.drawCircle(
          mark,
          0.36 * lineGap,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.3, 0.11 * lineGap)
            ..color = palette.ink,
        );
        record(
          Rect.fromCircle(center: mark, radius: 0.5 * lineGap),
          const SymbolDescriptor.openHiHat(),
        );
      }
    }

    // 5b) Tie arcs: each continuation is joined to the engraved note it
    // prolongs, on the head side (away from the stem), like the Partition view.
    final headHalf = Smufl.noteheadWidth * lineGap / 2;
    for (final n in tieContinuations) {
      final from = n.tieFromMs;
      if (from == null) continue;
      final x1 = xForTime(from.toDouble()) + headHalf;
      final x2 = xForTime(n.startMs.toDouble()) - headHalf;
      // Cull only when the whole span is off-screen: a chain crossing the edge
      // still shows its arc up to the clip.
      if (x2 < margin - lineGap || x1 > size.width - margin + lineGap) continue;
      final y = noteY(n);
      final bowUp = !stemUpOf(n);
      _drawTieArc(canvas, x1, x2, y, lineGap, bowUp);
      record(
        Rect.fromLTRB(
          math.min(x1, x2),
          y - lineGap * (bowUp ? 1.6 : 0.4),
          math.max(x1, x2),
          y + lineGap * (bowUp ? 0.4 : 1.6),
        ),
        const SymbolDescriptor.tie(),
      );
    }

    canvas.restore(); // end the scrolling-glyph clip
    seenFrom = double.negativeInfinity;
  }

  /// Staff space of the drum staff, as drawn: the names, the notes and the
  /// count fill the sheet.
  double _drumSpace(
    double height, {
    required bool compact,
    required double room,
  }) => math.min(
    math.min(height / (compact ? 17.8 : 19.4), 31) * noteScale,
    room / 14.8,
  );

  /// What a drum staff needs under its last line, count included.
  static const double _drumsBelow = 5.1;

  /// Whether another piece struck with [n], by the same limb, is written one
  /// step under it.
  static bool _touchesHeadBelow(List<TimedNote> sorted, TimedNote n) {
    final step = n.diatonic;
    if (step == null) return false;
    for (var i = _firstFrom(sorted, n.startMs); i < sorted.length; i++) {
      final o = sorted[i];
      if (o.startMs > n.startMs) return false;
      if (o.voice == n.voice && o.diatonic == step - 1) return true;
    }
    return false;
  }

  /// Playable notes and tie continuations interleaved by onset — a stable merge
  /// of two start-sorted lists, so beam groups see the engraved member order.
  static List<TimedNote> _mergedByStart(List<TimedNote> a, List<TimedNote> b) {
    if (b.isEmpty) return a;
    if (a.isEmpty) return b;
    final merged = <TimedNote>[];
    var i = 0, j = 0;
    while (i < a.length && j < b.length) {
      merged.add(a[i].startMs <= b[j].startMs ? a[i++] : b[j++]);
    }
    merged
      ..addAll(a.sublist(i))
      ..addAll(b.sublist(j));
    return merged;
  }

  /// What is read once from the notes of a piece, since they are painted again
  /// at every frame. Kept with the list of notes.
  static final _pieces = Expando<_Piece>();

  _Piece _pieceOf() {
    final known = _pieces[notes];
    if (known != null &&
        identical(known.continuations, tieContinuations) &&
        identical(known.measures, measureStartMs)) {
      return known;
    }
    final drawn = _mergedByStart(notes, tieContinuations);
    return _pieces[notes] = _Piece(
      notes: notes,
      continuations: tieContinuations,
      measures: measureStartMs,
      drawn: drawn,
      beamGroups: _beamGroupsOf(drawn),
    );
  }

  /// The beam groups of [drawNotes] (start-sorted).
  List<List<TimedNote>> _beamGroupsOf(List<TimedNote> drawNotes) =>
      beamGroupsOf(
        drawNotes,
        member: (n) => (
          beams: n.beams,
          staff: n.staff,
          voice: n.voice,
          onset: n.startMs,
          isGrace: n.isGrace,
          isChord: n.isChord,
        ),
        reaches: _beamReaches,
      );

  /// Whether a beam can run from [a] to [b]: within one bar, or across the bar
  /// line when nothing separates them. Keeps a group whose end is missing from
  /// stretching to a later bar.
  bool _beamReaches(TimedNote a, TimedNote b) =>
      _slotOf(a.startMs) == _slotOf(b.startMs) ||
      a.startMs + a.durationMs >= b.startMs - 2;

  /// Size of a clef change relative to the clef at the head of the staff, and
  /// the smallest it shrinks to between two close notes.
  static const double _clefChangeScale = 0.7;
  static const double _minClefChangeScale = 0.5;

  /// Width of the widest clef glyph, in staff spaces at full size.
  static const double _clefWidth = 2.8;

  /// The clef changes on [staff]: the first note under each new clef, the space
  /// (in staff spaces) to leave between the clef and that note's centre, and the
  /// onset before it on the staff.
  List<({TimedNote note, double clearance, int previousMs})> _clefChanges(
    int staff,
    double Function(int) barGapOf,
  ) {
    final changes = <({TimedNote note, double clearance, int previousMs})>[];
    for (final (:note, :previousMs, :altered) in _pieceOf().newClefs(staff)) {
      final n = note;
      var clearance = Smufl.noteheadWidth / 2;
      if (altered) {
        clearance = Smufl.noteheadWidth / 2 + _accidentalOffset;
      }
      // Printed music puts the clef before the bar line.
      final slot = _slotOf(n.startMs);
      if (slot > 0 && measureStartMs[slot] == n.startMs) {
        clearance = math.max(
          clearance,
          barGapOf(slot) + _barReach(slot).left - 0.1,
        );
      }
      changes.add((
        note: n,
        clearance: clearance + 0.3,
        previousMs: previousMs,
      ));
    }
    return changes;
  }

  /// A tie between two same-pitch heads: an arc from the previous head's
  /// right edge to the continuation's left edge, bowed on the head side. The
  /// bow grows with the span (clamped) so a tie crossing a whole measure
  /// arches over the glyphs between the heads instead of slicing through
  /// them as a near-horizontal line; it is also drawn lighter than the
  /// notation it crosses.
  void _drawTieArc(
    Canvas canvas,
    double x1,
    double x2,
    double y,
    double lineGap,
    bool bowUp,
  ) {
    final dir = bowUp ? -1.0 : 1.0;
    final yEdge = y + dir * lineGap * 0.55;
    final bow = ((x2 - x1).abs() * 0.12).clamp(lineGap, lineGap * 2.6);
    canvas.drawPath(
      Path()
        ..moveTo(x1, yEdge)
        ..quadraticBezierTo((x1 + x2) / 2, yEdge + dir * bow, x2, yEdge),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = Smufl.stemThickness * lineGap
        ..color = palette.crafted
            ? palette.slur
            : palette.staffLine.withValues(alpha: 0.55),
    );
  }

  /// Repeat notation over the scrolling staff (change: add-repeat-unrolling):
  /// per played slot, the repeat barlines (thick line + dots on the repeated
  /// side), the volta bracket + label above the system, the measure-repeat `%`
  /// sign and segno/coda signs — each recorded for the long-press help. A
  /// repeated written measure scrolls past once per pass, its marks each time.
  void _drawRepeatDecors(
    Canvas canvas,
    void Function(Rect, SymbolDescriptor) record, {
    required double Function(double) xForTime,
    required double Function(int) barGapOf,
    required List<Rect> Function(num, num) inkBetween,
    required double headEnd,
    required double rightEdge,
    required double systemTop,
    required double systemBottom,
    required double lineGap,
    required double trebleBottom,
    required double? bassBottom,
  }) {
    if (measureDecors.isEmpty) return;
    bool visible(double x) => x >= headEnd && x <= rightEdge;
    final ink = palette.crafted ? palette.barLine : palette.staffLine;
    final thick = Paint()
      ..color = ink
      ..strokeWidth = Smufl.thickBarlineThickness * lineGap;
    final thin = Paint()
      ..color = ink
      ..strokeWidth = Smufl.thinBarlineThickness * lineGap * 1.4;

    // Repeat dots: one pair per drawn staff, in the middle two gaps.
    void dots(double x) {
      for (final base in [trebleBottom, ?bassBottom]) {
        for (final dy in const [1.5, 2.5]) {
          canvas.drawCircle(
            Offset(x, base - dy * lineGap),
            lineGap * 0.22,
            Paint()..color = ink,
          );
        }
      }
    }

    for (
      var i = 0;
      i < measureDecors.length && i < measureStartMs.length;
      i++
    ) {
      final d = measureDecors[i];
      if (d.isNone) continue;
      final startT = measureStartMs[i].toDouble();
      final endT = i + 1 < measureStartMs.length
          ? measureStartMs[i + 1].toDouble()
          : songEndMs;
      if (xForTime(endT) < headEnd - 5 * lineGap ||
          xForTime(startT) > rightEdge + 5 * lineGap) {
        continue;
      }
      // The slot's opening bar sits [barGapOf] left of its downbeat; its closing
      // bar is the next slot's opening bar (the final bar at songEnd is not
      // shifted).
      final barX = xForTime(startT) - barGapOf(i);
      final openX = math.max(barX, headEnd);
      final closeX = i + 1 < measureStartMs.length
          ? xForTime(endT) - barGapOf(i + 1)
          : xForTime(endT);

      if (d.repeatForward && visible(barX)) {
        // ‖: — thick line on the bar, dots to its right (section starts).
        canvas.drawLine(
          Offset(openX - lineGap * 0.35, systemTop),
          Offset(openX - lineGap * 0.35, systemBottom),
          thick,
        );
        dots(openX + lineGap * _repeatDotX(i));
        record(
          Rect.fromLTRB(
            openX - lineGap,
            systemTop,
            openX + lineGap,
            systemBottom,
          ),
          const SymbolDescriptor.repeatBarline(forward: true),
        );
      }
      if (d.repeatBackward && visible(closeX)) {
        // :‖ — dots left of the bar, thick line on it (section ends).
        canvas.drawLine(
          Offset(closeX + lineGap * 0.35, systemTop),
          Offset(closeX + lineGap * 0.35, systemBottom),
          thick,
        );
        dots(closeX - lineGap * _repeatDotX(i + 1));
        record(
          Rect.fromLTRB(
            closeX - lineGap,
            systemTop,
            closeX + lineGap,
            systemBottom,
          ),
          const SymbolDescriptor.repeatBarline(forward: false),
        );
      }
      final volta = d.voltaLabel;
      if (volta != null) {
        // Bracket above the system spanning the slot, label at its start: the
        // label clears the staff, and both clear the notes under them.
        final l = openX;
        final r = math.min(closeX, rightEdge);
        if (r > l) {
          final top = inkBetween(
            startT - 2,
            endT - 2,
          ).map((ink) => ink.top).fold(systemTop, math.min);
          final y = math.max(top - lineGap * 1.9, lineGap * 0.3);
          canvas.drawLine(Offset(l, y), Offset(r, y), thin);
          canvas.drawLine(Offset(l, y), Offset(l, y + lineGap * 0.9), thin);
          final tp = TextPainter(
            text: TextSpan(
              text: volta,
              style: TextStyle(
                color: ink,
                fontSize: lineGap * 1.3,
                fontWeight: FontWeight.w600,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          tp.paint(canvas, Offset(l + lineGap * 0.4, y + lineGap * 0.15));
          record(
            Rect.fromLTRB(l, y - lineGap, r, y + lineGap * 1.4),
            SymbolDescriptor.volta(label: volta),
          );
        }
      }
      if (d.measureRepeat) {
        final cx = (openX + math.min(closeX, rightEdge)) / 2;
        if (visible(cx)) {
          final y = trebleBottom - 2 * lineGap;
          Smufl.draw(
            canvas,
            Smufl.repeat1Bar,
            cx,
            y,
            lineGap,
            ink,
            centerX: true,
          );
          record(
            Rect.fromCenter(
              center: Offset(cx, y),
              width: lineGap * 2.4,
              height: lineGap * 2.4,
            ),
            const SymbolDescriptor.measureRepeat(),
          );
        }
      }
      if (d.segno || d.coda) {
        final x = openX + lineGap * 1.2;
        if (visible(x)) {
          final y = systemTop - lineGap * 1.2;
          Smufl.draw(
            canvas,
            d.segno ? Smufl.segno : Smufl.coda,
            x,
            y,
            lineGap * 1.2,
            ink,
            centerX: true,
          );
          record(
            Rect.fromCenter(
              center: Offset(x, y - lineGap * 0.8),
              width: lineGap * 2.2,
              height: lineGap * 2.6,
            ),
            d.segno
                ? const SymbolDescriptor.segno()
                : const SymbolDescriptor.coda(),
          );
        }
      }
    }
  }

  void _drawStaffLines(
    Canvas canvas,
    double bottomLineY,
    double margin,
    double width,
    double lineGap,
    Paint linePaint, {
    double? left,
  }) {
    for (var i = 0; i < 5; i++) {
      final y = bottomLineY - i * lineGap;
      canvas.drawLine(
        Offset(left ?? margin, y),
        Offset(width - margin, y),
        linePaint,
      );
    }
  }

  /// Written diatonic step of the middle staff line under the treble mapping
  /// (B4) — where an empty `<unpitched/>` resolves, and the never-fall-back-
  /// to-MIDI stand-in for a percussion note missing its written position.
  static const int _midlineDiatonic = 4 * 7 + 6; // B4

  /// Baseline y for a clef glyph on the staff whose bottom line is at
  /// [bottom]: G/F/C sit on their declared `line`; the percussion clef is
  /// centred on the middle line whatever line the file declares (its SMuFL
  /// origin is the glyph's vertical centre).
  double _clefBaselineY(String sign, int line, double bottom, double gap) =>
      sign == 'percussion' ? bottom - 2 * gap : bottom - (line - 1) * gap;

  /// Diatonic value of the bottom staff line for a clef (sign on its `line`).
  /// Uses MIDI reference pitches through [_diatonic], so it shares the same
  /// written-diatonic scale as both [_diatonic] and [TimedNote.diatonic].
  /// The percussion staff maps written positions exactly as a treble
  /// (G, line 2) staff — the MusicXML convention for unpitched display
  /// placement — regardless of the file's declared clef line.
  int _clefBottomDiatonic(String sign, int line) {
    if (sign == 'percussion') return _diatonic(67) - 2; // E4, as treble
    final refMidi = switch (sign) {
      'F' => 53, // F3
      'C' => 60, // C4
      _ => 67, // G4
    };
    return _diatonic(refMidi) - (line - 1) * 2;
  }

  /// Index of the played slot ([measureStartMs]) containing instant [t] (ms),
  /// by binary search; -1 when there is no measure table.
  int _slotOf(num t) {
    if (measureStartMs.isEmpty) return -1;
    var lo = 0, hi = measureStartMs.length - 1;
    while (lo < hi) {
      final mid = (lo + hi + 1) >> 1;
      if (measureStartMs[mid] <= t) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return lo;
  }

  /// The played slots where more than one voice is engraved (notes, tie
  /// continuations or rests together) — where the two-voice percussion rest
  /// displacement applies.
  Set<int> _multiVoiceSlots(List<TimedNote> drawNotes) {
    final voices = <int, Set<int>>{};
    void add(num startMs, int voice) =>
        voices.putIfAbsent(_slotOf(startMs), () => <int>{}).add(voice);
    for (final n in drawNotes) {
      add(n.startMs, n.voice);
    }
    for (final r in rests) {
      add(r.startMs, r.voice);
    }
    return {
      for (final e in voices.entries)
        if (e.value.length > 1) e.key,
    };
  }

  /// Key signature (fifths) in force at the playhead: the armure of the measure
  /// containing [elapsedMs]. Falls back to the fixed [keyFifths] when no
  /// per-measure data is supplied (e.g. the demo score).
  int _keyFifthsAtPlayhead() {
    if (measureKeyFifths.isEmpty || measureStartMs.isEmpty) return keyFifths;
    final idx = _slotOf(elapsedMs);
    return idx < measureKeyFifths.length ? measureKeyFifths[idx] : keyFifths;
  }

  /// Time signature (beats, beat type) in force at the playhead, falling back
  /// to the fixed [beats]/[beatType] when no per-measure data is supplied.
  (int, int) _timeAtPlayhead() {
    final idx = _slotOf(elapsedMs);
    if (measureStartMs.isEmpty || idx >= measureTimes.length) {
      return (beats, beatType);
    }
    return (measureTimes[idx].beats, measureTimes[idx].beatType);
  }

  /// The clef (sign, line) in effect on [staff] at the current playhead — the
  /// latest note at/before [elapsedMs], else the first note on that staff.
  (String, int) _clefAtPlayhead(int staff) {
    TimedNote? chosen;
    final next = _firstFrom(notes, elapsedMs.floor() + 1);
    for (var i = next - 1; i >= 0 && chosen == null; i--) {
      if (notes[i].staff == staff) chosen = notes[i];
    }
    for (var i = next; i < notes.length && chosen == null; i++) {
      if (notes[i].staff == staff) chosen = notes[i];
    }
    if (chosen == null) return (staff >= 2 ? 'F' : 'G', staff >= 2 ? 4 : 2);
    return (chosen.clefSign, chosen.clefLine);
  }

  /// Written-diatonic staff step for a MIDI pitch (fallback when a note carries
  /// no spelled [TimedNote.diatonic]). Uses the musical octave (`pitch~/12 - 1`,
  /// so MIDI 60 = C4) to match [TimedNote.diatonic]'s `octave*7 + step` scale.
  /// Enharmonics collapse (A♭→G) — acceptable for the MIDI-only demo/replay.
  int _diatonic(int pitch) {
    const whiteInOctave = {
      0: 0,
      1: 0,
      2: 1,
      3: 1,
      4: 2,
      5: 3,
      6: 3,
      7: 4,
      8: 4,
      9: 5,
      10: 5,
      11: 6,
    };
    final octave = pitch ~/ 12 - 1;
    final semitone = pitch % 12;
    return octave * 7 + (whiteInOctave[semitone] ?? 0);
  }

  /// SMuFL note head (plus a soft glow when under the playhead). [glyph] selects
  /// the head shape (filled/half/whole) for the note's duration.
  void _drawHead(
    Canvas canvas,
    Offset center,
    double lineGap,
    bool emphasized,
    Color color,
    String glyph,
  ) {
    if (emphasized) {
      canvas.drawCircle(
        center,
        lineGap * 1.1,
        Paint()
          ..color = color.withValues(alpha: 0.45)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
    }
    final headLeft = center.dx - Smufl.noteheadWidth * lineGap / 2;
    Smufl.draw(canvas, glyph, headLeft, center.dy, lineGap, color);
  }

  /// Notehead glyph for a note: open for half/whole, filled otherwise. Uses the
  /// parsed [TimedNote.noteType] when present, else infers from the written
  /// length ([TimedNote.quarters]) — matching the engraved Partition view.
  ///
  /// A cymbal (the bridged x / xOpen head class, derived once in the shared
  /// crate — never re-derived from GM ranges here) takes the x form following
  /// the same duration class: filled x for quarter and shorter, the open x
  /// forms for half and whole.
  String _headGlyph(TimedNote n) {
    if (n.headClass == HeadClass.x || n.headClass == HeadClass.xOpen) {
      return switch (n.noteType) {
        'whole' => Smufl.noteheadXWhole,
        'half' => Smufl.noteheadXHalf,
        _ => Smufl.noteheadXBlack,
      };
    }
    switch (n.noteType) {
      case 'whole':
        return Smufl.noteheadWhole;
      case 'half':
        return Smufl.noteheadHalf;
      case null:
        final quarters = n.quarters ?? 1;
        if (quarters >= 3.5) return Smufl.noteheadWhole; // ~whole
        if (quarters >= 1.5) return Smufl.noteheadHalf; // ~half / dotted half
        return Smufl.noteheadBlack;
      default:
        return Smufl.noteheadBlack;
    }
  }

  static int _flagsOf(TimedNote n) =>
      beamCountOf(n.noteType, quarters: n.quarters ?? 1);

  static int _mostBeams(List<TimedNote> group) =>
      group.map(_flagsOf).reduce(math.max);

  /// Augmentation dots to the right of a note head.
  void _drawDots(
    Canvas canvas,
    Offset center,
    double lineGap,
    int dots,
    Color color,
  ) {
    for (var i = 0; i < dots; i++) {
      Smufl.draw(
        canvas,
        Smufl.augmentationDot,
        center.dx +
            Smufl.noteheadWidth * lineGap / 2 +
            lineGap * (0.3 + i * 0.5),
        center.dy,
        lineGap,
        color,
      );
    }
  }

  /// Stem length beyond the head anchor, in staff spaces (a standard octave).
  static const double _stemLen = 3.2;

  /// Stem and (for unbeamed notes) flags, attached at the head anchor on the
  /// side the stem points to.
  /// Whether the bar opening [slot] ends a repeat, and whether it starts one.
  ({bool ends, bool starts}) _repeatsAt(int slot) => (
    ends:
        slot > 0 &&
        slot <= measureDecors.length &&
        measureDecors[slot - 1].repeatBackward,
    starts: slot < measureDecors.length && measureDecors[slot].repeatForward,
  );

  /// Distance (staff spaces) from the bar opening [slot] to its repeat dots.
  /// Where one repeat ends and the next starts, each side carries a thick line
  /// the dots must stand clear of.
  double _repeatDotX(int slot) {
    final (:ends, :starts) = _repeatsAt(slot);
    return ends && starts ? 0.95 : 0.55;
  }

  /// How far (staff spaces) the bar opening [slot] reaches on each side.
  ({double left, double right}) _barReach(int slot) {
    final (:ends, :starts) = _repeatsAt(slot);
    final dots = _repeatDotX(slot) + 0.22;
    return (
      left: ends ? dots : (starts ? 0.6 : 0.1),
      right: starts ? dots : (ends ? 0.6 : 0.1),
    );
  }

  /// An ornament sign stands a hair to the right of its head, over the middle of
  /// the head and its stem.
  static const double _signShift = .15;

  /// How far (staff spaces) the outermost heads of the piece reach above the
  /// top staff and below the bottom one.
  ({double above, double below}) _reachPastSystem({required bool twoStaff}) {
    var above = 0.0, below = 0.0;
    for (final n in notes.followedBy(tieContinuations)) {
      final step =
          (n.clefSign == 'percussion'
              ? n.diatonic ?? _midlineDiatonic
              : n.diatonic ?? _diatonic(n.pitch)) -
          _clefBottomDiatonic(n.clefSign, n.clefLine);
      if (!twoStaff || n.staff < 2) above = math.max(above, (step - 8) / 2);
      if (!twoStaff || n.staff >= 2) below = math.max(below, -step / 2);
    }
    const room = 0.7; // for the head
    above += room;
    for (final n in notes) {
      final ornament = n.ornament;
      if (ornament == null || (twoStaff && n.staff >= 2)) continue;
      final step =
          (n.diatonic ?? _diatonic(n.pitch)) -
          _clefBottomDiatonic(n.clefSign, n.clefLine);
      above = math.max(
        above,
        (step - 8) / 2 +
            ornamentReach(
              ornament.kind,
              stem: n.stemUp ?? step < 4 ? _stemLen : null,
            ),
      );
    }
    return (above: above, below: below + room);
  }

  /// Index of the first of the start-sorted [sorted] at or after [ms].
  static int _firstFrom(List<TimedNote> sorted, num ms) {
    var lo = 0, hi = sorted.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (sorted[mid].startMs < ms) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return lo;
  }

  void _drawStemFlag(
    Canvas canvas,
    Offset center,
    double lineGap,
    Color color,
    int flags,
    bool up,
  ) {
    final anchor = _stemAnchor(center, lineGap, up);
    final tipY = up
        ? anchor.dy - lineGap * _stemLen
        : anchor.dy + lineGap * _stemLen;
    canvas.drawLine(
      anchor,
      Offset(anchor.dx, tipY),
      Paint()
        ..color = color
        ..strokeWidth = Smufl.stemThickness * lineGap
        ..strokeCap = StrokeCap.round,
    );
    if (Smufl.flag(flags, up: up) case final glyph?) {
      Smufl.draw(canvas, glyph, anchor.dx, tipY, lineGap, color);
    }
  }

  /// Stem-attachment point on the note head for the given direction: the head's
  /// right edge going up, its left edge going down.
  Offset _stemAnchor(Offset center, double lineGap, bool up) {
    final headLeft = center.dx - Smufl.noteheadWidth * lineGap / 2;
    return up
        ? Offset(
            headLeft + Smufl.stemUpAnchorX * lineGap,
            center.dy - Smufl.stemUpAnchorY * lineGap,
          )
        : Offset(
            headLeft + Smufl.stemDownAnchorX * lineGap,
            center.dy - Smufl.stemDownAnchorY * lineGap,
          );
  }

  /// The number of each tuplet of a beamed group, outside its beam, once when
  /// several beams share a tuplet ([numbered]).
  void _drawTuplets(
    Canvas canvas,
    void Function(Rect, SymbolDescriptor) record,
    List<Offset> pts,
    List<TimedNote> group,
    Set<(int, int, int)> numbered,
    double beamY,
    double lineGap,
    bool up,
  ) {
    for (var i = 0; i < group.length;) {
      final TimedNote(tuplet: count, tupletFromMs: start) = group[i];
      final first = i++;
      if (count == null || start == null) continue;
      while (i < group.length && group[i].tupletFromMs == start) {
        i++;
      }
      if (!numbered.add((group[first].staff, group[first].voice, start))) {
        continue;
      }
      final from = pts[first].dx;
      final to = pts[i - 1].dx;
      final y = beamY + (up ? -1.1 : 1.9) * lineGap;
      Smufl.draw(
        canvas,
        Smufl.tupletNumber(count),
        (from + to) / 2,
        y,
        lineGap * 0.6,
        palette.ink,
        centerX: true,
      );
      record(
        Rect.fromLTRB(from, y - lineGap, to, y + lineGap),
        SymbolDescriptor.tuplet(actual: count),
      );
    }
  }

  /// One straight beam across a group of note heads, on the side [up] points
  /// to, with stems of varying length reaching it (matching the Partition
  /// engraving), with the further beams of its short notes. A [knee]
  /// beam sits at its own height and each stem reaches it from its own side.
  void _drawBeam(
    Canvas canvas,
    List<Offset> pts,
    List<TimedNote> group,
    double lineGap,
    bool up, {
    ({double y, List<bool> ups})? knee,
  }) {
    final color = palette.crafted
        ? palette.stem
        : palette.staffLine.withValues(alpha: 0.75);
    final stemPaint = Paint()
      ..color = color
      ..strokeWidth = Smufl.stemThickness * lineGap
      ..strokeCap = StrokeCap.round;

    final anchors = [
      for (var i = 0; i < pts.length; i++)
        _stemAnchor(pts[i], lineGap, knee?.ups[i] ?? up),
    ];
    // Flat beam clearing the extreme head of the group by the stem length.
    final beamY =
        knee?.y ??
        (up
            ? anchors.map((a) => a.dy).reduce(math.min) - lineGap * _stemLen
            : anchors.map((a) => a.dy).reduce(math.max) + lineGap * _stemLen);
    // The beams stack on the first stem's side, so a stem coming from the other
    // side runs on to reach them.
    final towardsHeads = (up ? 1.0 : -1.0) * lineGap;
    for (final (i, a) in anchors.indexed) {
      final runsOn = knee != null && knee.ups[i] != up
          ? beamDepth(_flagsOf(group[i])) * towardsHeads
          : 0;
      canvas.drawLine(a, Offset(a.dx, beamY + runsOn), stemPaint);
    }
    final beamPaint = Paint()
      ..color = color
      ..strokeWidth = Smufl.beamThickness * lineGap;
    final xs = [for (final a in anchors) a.dx];
    final spans = beamSpansOf(
      group.map(_flagsOf).toList(),
      struckWithPrevious: (i) =>
          group[i].isChord && group[i].startMs == group[i - 1].startMs,
    );
    for (final span in spans) {
      final (from, to) = beamEdges(span, xs, lineGap);
      final y = beamY + span.level * beamStep * towardsHeads;
      canvas.drawLine(Offset(from, y), Offset(to, y), beamPaint);
    }
  }

  void _drawLedgerLines(
    Canvas canvas,
    double x,
    double y,
    double bottomLineY,
    double topLineY,
    double lineGap,
    Paint linePaint,
  ) {
    for (var ly = bottomLineY + lineGap; ly <= y + 0.5; ly += lineGap) {
      canvas.drawLine(
        Offset(x - lineGap, ly),
        Offset(x + lineGap, ly),
        linePaint,
      );
    }
    for (var ly = topLineY - lineGap; ly >= y - 0.5; ly -= lineGap) {
      canvas.drawLine(
        Offset(x - lineGap, ly),
        Offset(x + lineGap, ly),
        linePaint,
      );
    }
  }

  @override
  bool shouldRepaint(StaffPainter old) =>
      old.elapsedMs != elapsedMs ||
      old.headColor != headColor ||
      old.activeNotes != activeNotes ||
      old.notes != notes ||
      old.rests != rests ||
      old.tieContinuations != tieContinuations ||
      old.measureStartMs != measureStartMs ||
      old.measureDecors != measureDecors ||
      old.writtenMeasureOf != writtenMeasureOf ||
      old.measureKeyFifths != measureKeyFifths ||
      old.measureTimes != measureTimes ||
      old.mistakeColors != mistakeColors ||
      old.lookAheadMs != lookAheadMs ||
      old.onsetGapMs != onsetGapMs ||
      old.calmSpeed != calmSpeed ||
      old.measureMs != measureMs ||
      old.noteScale != noteScale ||
      old.palette != palette ||
      old.practiceRange != practiceRange ||
      old.showPlayhead != showPlayhead ||
      old.drums != drums ||
      old.foot != foot ||
      old.timeOriginFraction != timeOriginFraction;
}

/// What a list of notes says, whatever the moment and the size it is drawn at.
class _Piece {
  _Piece({
    required List<TimedNote> notes,
    required this.continuations,
    required this.measures,
    required this.drawn,
    required this.beamGroups,
  }) : treble = notes.any((n) => n.staff == 1),
       bass = notes.any((n) => n.staff >= 2),
       percussion = drawn.any((n) => n.clefSign == 'percussion'),
       beamed = {for (final g in beamGroups) ...g} {
    multiVoice = percussion && spansMultipleVoices(notes);
  }

  final List<TimedNote> continuations;
  final List<int> measures;

  /// The notes and the tie continuations, by onset.
  final List<TimedNote> drawn;
  final List<List<TimedNote>> beamGroups;
  final Set<TimedNote> beamed;
  final bool treble;
  final bool bass;
  final bool percussion;
  late final bool multiVoice;

  /// How far the notes go past the staves, with two staves or one, and in the
  /// drawn style or not.
  final Map<(bool, bool), ({double above, double below})> reaches = {};

  final Map<int, List<_NewClef>> _clefs = {};

  /// The first note under each new clef of [staff].
  List<_NewClef> newClefs(int staff) => _clefs.putIfAbsent(staff, () {
    final onStaff = drawn.where((n) => n.staff == staff).toList();
    return [
      for (var i = 1; i < onStaff.length; i++)
        if (onStaff[i].clefSign != onStaff[i - 1].clefSign ||
            onStaff[i].clefLine != onStaff[i - 1].clefLine)
          (
            note: onStaff[i],
            previousMs: onStaff[i - 1].startMs,
            altered: onStaff
                .skip(i)
                .takeWhile((m) => m.startMs == onStaff[i].startMs)
                .any((m) => m.accidental != null),
          ),
    ];
  });
}

/// A note under a new clef, the onset before it on the staff, and whether an
/// accidental stands before it.
typedef _NewClef = ({TimedNote note, int previousMs, bool altered});
