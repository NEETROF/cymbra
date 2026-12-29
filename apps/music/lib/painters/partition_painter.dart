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
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals, setEquals;
import 'package:flutter/material.dart';

import '../src/rust/api/musicxml.dart';
import '../state/drum_kit.dart' show isDrumPieceInFocus, isFootEvent;
import '../state/notation_playback.dart'
    show
        clefInForce,
        clefSignLetter,
        diatonicOfPitch,
        measureDivisionsOf,
        openingClefsOf,
        openingTimeOf,
        restFillsMeasure;
import '../state/note_ornament.dart';
import '../state/player_data.dart' show Hand, playedMeasureAt;
import '../state/printed_notes.dart';
import '../state/tempo_timeline.dart';
import '../state/tuplet_groups.dart';
import 'awaited_outline.dart';
import 'beam_groups.dart';
import 'drum_staff.dart';
import 'label_cache.dart';
import 'notation_palette.dart';
import 'ornament_sign.dart';
import 'partition_spacing.dart';
import 'smufl.dart';
import 'staff_hit_index.dart';

/// One engraved measure's tappable rectangle, in the scrollable **content**
/// coordinates of the Partition canvas (change: add-measure-range-practice, D5).
typedef MeasureHit = ({int measure, Rect rect});

/// The measure whose rectangle contains [position], or null when the tap fell
/// outside every measure (the header, a gutter, the gap between systems). Pure
/// and host-testable — the whole of the tap-on-score picker's geometry logic.
int? measureAtPosition(List<MeasureHit> rects, Offset position) {
  for (final hit in rects) {
    if (hit.rect.contains(position)) return hit.measure;
  }
  return null;
}

/// The measure nearest to [position], for a finger that drags past the edge of
/// a line. Null when nothing is drawn.
int? measureNearest(List<MeasureHit> rects, Offset position) {
  MeasureHit? best;
  var least = double.infinity;
  for (final hit in rects) {
    final rect = hit.rect;
    final dx = math.max(rect.left - position.dx, position.dx - rect.right);
    final dy = math.max(rect.top - position.dy, position.dy - rect.bottom);
    // The line counts before the place on it.
    final distance = math.max(0.0, dy) * 8 + math.max(0.0, dx);
    if (distance < least) {
      least = distance;
      best = hit;
    }
  }
  return best?.measure;
}

/// Where the two handles of [range] stand among the drawn measures: at the
/// left of the first, at the right of the last. Null for one out of view.
({Offset? start, Offset? end}) handlesOf(
  List<MeasureHit> rects,
  ({int start, int end}) range,
) {
  Rect? of(int measure) {
    for (final hit in rects) {
      if (hit.measure == measure) return hit.rect;
    }
    return null;
  }

  return (start: of(range.start)?.centerLeft, end: of(range.end)?.centerRight);
}

/// Draws engraved notation ("Partition" mode) from a parsed [ScoreDocument] and
/// its laid-out [System]s, using SMuFL/Bravura glyphs for note heads, clefs,
/// flags, accidentals, rests and dynamics. Stems, beams, staff and ledger lines
/// are stroked at Bravura's engraving thicknesses; stem attachment uses the
/// font's note-head anchors. During playback it also draws a playhead cursor and
/// highlights the notes at the playhead (see [elapsedMs]/[measureStartMs]).
/// One line of the page shown while playing: which [system], from where, and
/// whether it already took the place of a played one.
typedef PageLine = ({int system, double top, double height, bool coming});

/// The systems on a page of [rows] lines while [current] is played. Lines never
/// move: a played one gives its place to the one that comes [rows] lines later.
/// At the end of the piece there is nothing to come, and it stays.
///
/// [origin] is the line that heads the page: the first one, or the one to play
/// when it would otherwise be under what starts the piece.
List<({int system, bool coming})> pageOf({
  required int current,
  required int rows,
  required int count,
  int origin = 0,
}) {
  if (count <= rows) {
    return [
      for (var i = 0; i < count; i++)
        (system: (origin + i) % count, coming: false),
    ];
  }
  final first = current - (current - origin) % rows;
  return [
    for (var i = first; i < first + rows; i++)
      if (i < current && i + rows < count)
        (system: i + rows, coming: true)
      else
        (system: i < count ? i : i - rows, coming: false),
  ];
}

/// Where the lines of a system stand: its top and bottom, and the lowest line of
/// each staff.
typedef _SystemLines = ({
  double top,
  double treble,
  double bass,
  double bottom,
});

class PartitionPainter extends CustomPainter {
  final ScoreDocument document;
  final List<System> systems;

  /// Playback playhead (ms) and per-measure start times, so the cursor and note
  /// highlighting track the current position. [activeNotes] are the held MIDI
  /// pitches (a highlighted note reads "correct" when held, else "expected").
  /// With repeats, [measureStartMs] holds **played slots**; [writtenMeasureOf]
  /// (aligned, empty = identity) maps each slot back to the written measure so
  /// the cursor lands on the engraved bar being performed — jumping backward
  /// when a repeat returns.
  final double elapsedMs;
  final List<int> measureStartMs;
  final List<int> writtenMeasureOf;
  final double songEndMs;

  /// The tempos as played, so the cursor sits at the musical position reached
  /// and not at the share of time elapsed.
  final TempoTimeline tempo;
  final Set<int> activeNotes;

  /// Which hand(s) to engrave. When a single hand is selected the unselected
  /// staff is collapsed entirely (lines, clef, signatures and notes).
  ///
  /// **Keyboard scores only** (change: add-practice-focus-controls): a drum
  /// part has one staff, and isolates through [mutedDrumPieces] instead.
  final Hand selectedHands;

  /// The kit pieces the session does not ask for (change:
  /// add-practice-focus-controls) — `PlayerData.mutedDrumPieces`, passed in so
  /// this painter applies the SAME rule as `visibleNotes` rather than a second
  /// one of its own. Empty (the default) draws the whole kit.
  final Set<String> mutedDrumPieces;

  /// Visible vertical window (content coordinates) for viewport culling: only
  /// systems intersecting `[viewTop, viewBottom]` (plus a small margin) are
  /// engraved, so a long score doesn't re-draw every off-screen system on each
  /// playback frame. When either is null (previews, single-system overlays,
  /// tests) the whole score is painted — the previous behaviour.
  final double? viewTop;
  final double? viewBottom;

  /// Staff space (distance between two staff lines), in pixels. Everything else
  /// is derived from it so the engraving scales as one unit; the score-size
  /// setting passes `12 × factor` here.
  final double staffSpace;

  /// Colour set (dark surface or paper) the engraving is drawn with.
  final NotationPalette palette;

  /// Optional side channel (change: add-notation-help, D1): when supplied, each
  /// engraved symbol records its on-screen rect + [SymbolDescriptor] into it so a
  /// long-press can be resolved to the symbol under the finger. Cleared/refilled
  /// every [paint]; a null index leaves rendering byte-identical.
  final StaffHitIndex? hitIndex;

  /// The active practice measure range, highlighted on the score (change:
  /// add-measure-range-practice, D5). Null for a full run — nothing is tinted.
  final ({int start, int end})? practiceRange;

  /// Sink filled during [paint] with each engraved measure's rectangle in
  /// **content** coordinates, so the view can hit-test a tap back to a measure
  /// (the tap-on-score range picker). Only measures actually painted are
  /// recorded — culled, off-screen systems can't be tapped anyway. Null (the
  /// default) disables the collection entirely.
  final List<MeasureHit>? hitRects;

  PartitionPainter({
    required ScoreDocument document,
    required this.systems,
    this.elapsedMs = 0,
    this.measureStartMs = const [],
    this.writtenMeasureOf = const [],
    this.songEndMs = 0,
    this.tempo = TempoTimeline.none,
    this.activeNotes = const {},
    this.selectedHands = Hand.both,
    this.mutedDrumPieces = const {},
    this.viewTop,
    this.viewBottom,
    this.textFontFamily,
    this.staffSpace = 12,
    this.palette = NotationPalette.dark,
    this.hitIndex,
    this.practiceRange,
    this.hitRects,
    this.page,
    this.nextLabel = '',
    this.handles = false,
    this.drums,
  }) : document = printedOnly(document);

  /// The names and the count of a drum part, on the page of the player. The
  /// page is then laid out as drawn for the drums.
  final DrumStaff? drums;

  /// Whether the page is laid out as drawn for the drums.
  bool get _drumPage => drums != null && _isPercussion;

  /// How far the line being drawn is pushed right by the names of the pieces.
  double _lead = 0;

  /// Draws a handle at each end of [practiceRange], to be dragged.
  final bool handles;

  /// The lines of the page shown while playing, in place of the whole score
  /// from top to bottom. Null lays every system under the previous one.
  final List<PageLine>? page;

  /// The word on the first line that was replaced by a coming one.
  final String nextLabel;

  /// Font family for the engraved *words* (tempo marks, lyrics, fingerings) —
  /// the music glyphs come from [Smufl] regardless. Null keeps the platform
  /// default, which is what the app ships; tests name a face so their goldens
  /// show words instead of the framework's box glyphs.
  final String? textFontFamily;

  /// Records an engraved [descriptor] at [region] into the hit index, if one is
  /// attached. A no-op otherwise, so drawing is unaffected.
  void _record(Rect region, SymbolDescriptor descriptor) =>
      hitIndex?.add(region.translate(_lead, 0), descriptor);

  static const Map<String, int> _semitoneOfStep = {
    'C': 0,
    'D': 2,
    'E': 4,
    'F': 5,
    'G': 7,
    'A': 9,
    'B': 11,
  };

  int _midiOf(Pitch p) =>
      (p.octave + 1) * 12 + (_semitoneOfStep[p.step] ?? 0) + p.alter;

  /// The measure index containing the playhead and the fraction within it, or
  /// null when there is no timing (demo score) or the playhead is out of range.
  ({int index, double fraction})? get _cursor {
    final at = playedMeasureAt(
      elapsedMs,
      measureStartMs: measureStartMs,
      songEndMs: songEndMs,
      tempo: tempo,
    );
    if (at == null) return null;
    // Map the played slot to the written measure it performs, so the cursor
    // (and the current-measure wash) land on the engraved bar.
    final i = at.index;
    return (
      index: i < writtenMeasureOf.length ? writtenMeasureOf[i] : i,
      fraction: at.fraction,
    );
  }

  /// Shorthand for [staffSpace] — every other metric derives from it.
  double get _s => staffSpace;
  double get _staffHeight => 4 * _s;
  double get _interStaff => 8 * _s; // treble bottom → bass top
  double get _topPad => // words/dynamics above
      (_drumPage ? 4.6 : math.max(5, _ornamentRoom)) * _s;

  /// What the highest ornament sign needs over the first staff.
  late final double _ornamentRoom = () {
    var room = 0.0;
    late final clefs = openingClefsOf(document);
    for (final m in document.measures) {
      for (final n in m.notes) {
        final (ornament, pitch) = (n.ornament, n.pitch);
        if (ornament == null || pitch == null) continue;
        if (_twoStaff && n.staff >= 2 || !_showsStaff(n.staff)) continue;
        final clef = _clefFor(
          clefs[m.index],
          n.staff,
          changes: m.clefs,
          position: n.positionDivisions,
        );
        final over = (diatonicOfPitch(pitch) - _clefBottomDiatonic(clef)) / 2;
        final up = switch (n.stem) {
          StemDir.up => true,
          StemDir.down => false,
          null => over < 2,
        };
        room = math.max(
          room,
          over - 4 + ornamentReach(ornament.kind, stem: up ? _stemLen : null),
        );
      }
    }
    return room;
  }();

  /// Room under the bass staff: the full lyrics lane when the piece carries
  /// lyrics, otherwise just ledger-line clearance — an instrumental piece
  /// paying for an empty lyrics lane on every system is what pushed the next
  /// line's bass staff off short viewports.
  double get _bottomPad => (_drumPage ? 3.8 : (_hasLyrics ? 4.5 : 3.0)) * _s;
  double get _systemGap => 2.5 * _s;
  static const double _stemLen = 3.5; // staff spaces

  /// The stems of the foot leave the room of the count under them.
  static const double _footStemLen = 3;

  /// From a head's left edge to the left edge of its accidental, in staff
  /// spaces.
  static const double _accidentalOffset = 1.5;

  late final bool _hasLyrics = document.measures.any(
    (m) => m.notes.any((n) => n.lyric != null),
  );

  /// The clef a staff carries when the score declares none: a percussion part
  /// is always on the percussion clef, a second staff on F, the first on G.
  Clef _defaultClefFor(int staff) {
    if (_isPercussion) {
      return const Clef(
        staff: 1,
        sign: ClefSign.percussion,
        line: 2,
        positionDivisions: 0,
      );
    }
    if (staff >= 2) {
      return const Clef(
        staff: 2,
        sign: ClefSign.f,
        line: 4,
        positionDivisions: 0,
      );
    }
    return const Clef(
      staff: 1,
      sign: ClefSign.g,
      line: 2,
      positionDivisions: 0,
    );
  }

  /// Vertical nudge of a rest on a two-voice percussion staff: the feet's
  /// rests sit below the middle line, the hands' above, so the two voices stay
  /// readable apart. Zero everywhere else.
  double _percRestOffset(bool percTwoVoice, int voice) {
    if (!percTwoVoice) return 0;
    return voice >= 2 ? _s : -_s;
  }

  /// The head colour of a note the playhead sits on: the success colour while
  /// it is actually held, the hand's own colour lifted toward the emphasis
  /// tint otherwise.
  Color _playheadHeadColor(int soundId, Color handColor) =>
      activeNotes.contains(soundId)
      ? palette.correct
      : palette.crafted
      ? handColor
      : Color.lerp(handColor, palette.emphasisTint, 0.55)!;

  /// Stem direction: the score's own when it declares one; otherwise the voice
  /// on a percussion staff (hands up, feet down) and the head's side of the
  /// middle line anywhere else.
  bool _stemUp(NoteEvent note, double y, double midY) {
    if (note.stem != null) return note.stem == StemDir.up;
    return _isPercussion ? note.voice < 2 : y >= midY;
  }

  /// Whether the document is a percussion score — every non-rest note
  /// unpitched, and at least one (change: add-drum-notation-render). Mirrors
  /// the crate's classification, so the painter routes to the percussion
  /// engraving rules exactly when the schedule and the player do.
  late final bool _isPercussion =
      document.measures.any((m) => m.notes.any((n) => n.unpitched != null)) &&
      !document.measures.any((m) => m.notes.any((n) => n.pitch != null));

  /// Whether the percussion part spans more than one voice — the hands/feet
  /// split then keys on the voice; a single-voice export falls back to the
  /// General MIDI numbers (see `isFootEvent`).
  late final bool _percMultiVoice = () {
    int? seen;
    for (final m in document.measures) {
      for (final n in m.notes) {
        if (n.isRest) continue;
        seen ??= n.voice;
        if (n.voice != seen) return true;
      }
    }
    return false;
  }();

  static const Map<String, int> _stepOrder = {
    'C': 0,
    'D': 1,
    'E': 2,
    'F': 3,
    'G': 4,
    'A': 5,
    'B': 6,
  };

  Color get _ink => palette.ink;

  /// Whether [staff]'s glyphs are drawn for the current [selectedHands]
  /// (staff 1 = right hand, staff 2+ = left hand) — the visibility predicate.
  ///
  /// The staff-collapse rule is **scoped to keyboard scores**: a percussion
  /// part has exactly one staff, so its lines, clef and time signature are
  /// always drawn and the hand filter hides **events** instead (see
  /// [_showsPercussionEvent]) — collapsing "the unselected hand's staff"
  /// would erase the only staff there is.
  bool _showsStaff(int staff) =>
      _isPercussion ||
      switch (selectedHands) {
        Hand.both => true,
        Hand.right => staff == 1,
        Hand.left => staff >= 2,
      };

  /// Whether the focus selection shows this percussion event (change:
  /// add-practice-focus-controls).
  ///
  /// This painter engraves from the **document**, not from the player's
  /// `visibleNotes`, so it is the one surface that has to apply the filter
  /// itself — which is exactly why it takes the selection as data
  /// ([mutedDrumPieces]) and re-applies the same rule, rather than reaching for
  /// a second one. The rule it used to apply was the hands/feet reading, which
  /// no longer exists.
  ///
  /// A **rest** carries no General MIDI number, so it belongs to no piece and
  /// stays visible: the groove's silence is the whole part's. An unresolved
  /// note (no number) is in focus for the same reason a piece the kit model
  /// never enumerated is — a selection that says nothing about it must not
  /// filter it out.
  bool _showsPercussionEvent(NoteEvent note) {
    if (mutedDrumPieces.isEmpty || note.isRest) return true;
    final gm = note.unpitched?.gmNumber;
    return gm == null || isDrumPieceInFocus(gm, mutedDrumPieces);
  }

  /// A grand staff is drawn only when both hands are shown; selecting a single
  /// hand collapses the other staff and lays out one staff per system. A
  /// percussion score always lays out its single staff.
  bool get _twoStaff =>
      !_isPercussion && document.staves >= 2 && selectedHands == Hand.both;

  /// The kept staff when a single hand is shown — its clef/armature/time sit on
  /// the lone staff (bass for the left hand, treble otherwise; always the one
  /// percussion staff on a drum part).
  int get _soloStaff => !_isPercussion && selectedHands == Hand.left ? 2 : 1;

  double get _systemHeight =>
      _topPad +
      _staffHeight +
      (_twoStaff ? _interStaff + _staffHeight : 0) +
      _bottomPad;

  double heightFor(double width) =>
      systems.length * (_systemHeight + _systemGap) + _systemGap;

  /// Vertical distance between consecutive system tops (matches `paint`).
  double get systemStride => _systemHeight + _systemGap;

  /// Height of one engraved system without the inter-system gap — the span
  /// that must be on screen for a line to be fully readable.
  double get systemHeight => _systemHeight;

  /// Whether each system has the staves of both hands.
  bool get hasTwoStaves => _twoStaff;

  /// Padding above a system's first staff line (words/dynamics lane) — the
  /// part the auto-scroll may sacrifice before cutting actual staves.
  double get systemTopPad => _topPad;

  /// Y of the top of system [index] in the scrollable content (matches `paint`).
  double systemTopY(int index) => _systemGap + index * systemStride;

  /// Length of [measure] in divisions: its own signature's, or its content's
  /// when that runs longer — the span the timeline gives the same bar.
  int _divisionsOf(NotationMeasure measure) {
    final divisions = document.attributes.divisions;
    var span = measureDivisionsOf(measure.time, divisions);
    for (final n in measure.notes) {
      final end = n.positionDivisions + n.durationDivisions;
      if (end > span) span = end;
    }
    return span > 0 ? span : divisions * 4;
  }

  /// Opacity applied to systems the playhead has fully passed, so the current
  /// and upcoming lines stand out (`played-system dimming`).
  static const double _playedDim = 0.45;

  /// Index of the system containing measure [measureIndex], or null.
  int? _systemIndexOf(int measureIndex) {
    for (var i = 0; i < systems.length; i++) {
      if (systems[i].measures.contains(measureIndex)) return i;
    }
    return null;
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Refill the hit index from scratch every frame (side channel; no effect on
    // what is drawn).
    hitIndex?.clear();
    if (systems.isEmpty) return;
    // Each frame re-derives the hit geometry from what is actually engraved, so
    // it can never go stale against a re-layout or a scroll-driven cull.
    hitRects?.clear();
    final clefAt = openingClefsOf(document);
    final cursor = _cursor;
    // Systems before the one holding the playhead render dimmed; without a
    // playhead (stopped/untimed) every line keeps full opacity.
    final cursorSystem = cursor == null ? null : _systemIndexOf(cursor.index);
    if (page case final lines?) {
      var labelled = false;
      for (final line in lines) {
        final top =
            line.top + (line.height - systemStride) / 2 + _systemGap / 2;
        if (line.coming) {
          _paintComing(canvas, line, size.width, labelled ? '' : nextLabel);
          labelled = true;
        }
        _paintLine(canvas, line.system, size.width, top, clefAt, cursor);
      }
      return;
    }
    // Cull to the visible window when one is supplied, keeping one extra system
    // of margin on each side so scrolling never reveals an unpainted line.
    final vt = viewTop, vb = viewBottom;
    final cull = vt != null && vb != null;
    final margin = systemStride;
    var y = _systemGap;
    for (var i = 0; i < systems.length; i++) {
      final onScreen =
          !cull || (y + _systemHeight >= vt - margin && y <= vb + margin);
      if (onScreen) {
        final dimmed =
            !palette.crafted && cursorSystem != null && i < cursorSystem;
        if (dimmed) {
          // The layer's paint alpha fades the whole engraved line at once.
          canvas.saveLayer(
            Rect.fromLTWH(0, y - _systemGap / 2, size.width, systemStride),
            Paint()
              ..color = const Color(0xFFFFFFFF).withValues(alpha: _playedDim),
          );
        }
        _paintLine(canvas, i, size.width, y, clefAt, cursor);
        if (dimmed) canvas.restore();
      }
      y += _systemHeight + _systemGap;
    }
  }

  /// How far the tint of the measure being played reaches past the staves, in
  /// staff spaces: around the count on a drum page.
  double get _washAbove => _drumPage ? 5.5 : 3.8;
  double get _washBelow => _drumPage ? 5 : 2.5;

  /// How far the tint of a passage reaches past the staves, in staff spaces.
  static const double _passageReach = 4.3;

  void _paintHandle(Canvas canvas, double x, double top, double bottom) {
    final centre = Offset(x, (top + bottom) / 2);
    final line = Paint()
      ..color = palette.handRight
      ..strokeWidth = 3;
    final grip = Paint()
      ..color = palette.background
      ..strokeWidth = 1.6;
    canvas
      ..drawLine(Offset(x, top), Offset(x, bottom), line)
      ..drawCircle(centre, 11, line)
      ..drawLine(
        centre + const Offset(-3, -4),
        centre + const Offset(-3, 4),
        grip,
      )
      ..drawLine(
        centre + const Offset(3, -4),
        centre + const Offset(3, 4),
        grip,
      );
  }

  /// The tint of a line that took the place of a played one.
  void _paintComing(Canvas canvas, PageLine line, double width, String label) {
    canvas.drawRRect(
      RRect.fromLTRBR(
        -12,
        line.top + 3,
        width + 12,
        line.top + line.height - 3,
        const Radius.circular(14),
      ),
      Paint()..color = palette.accent.withValues(alpha: 0.055),
    );
    if (label.isEmpty) return;
    final word = cachedLabel(label, palette.words, 15, palette.accent);
    word.paint(canvas, Offset(width - 2 - word.width, line.top + 10));
  }

  /// One line, moved right to leave the names of the pieces before the first
  /// one of a drum page.
  void _paintLine(
    Canvas canvas,
    int index,
    double width,
    double top,
    List<Map<int, Clef>> clefAt,
    ({int index, double fraction})? cursor,
  ) {
    final names = drums;
    if (index > 0 || !_drumPage || names == null) {
      _paintMusic(canvas, index, width, top, clefAt, cursor);
      return;
    }
    const size = 15.0;
    _lead = names.widthOf(palette, size) + 14;
    names.paintNames(
      canvas,
      palette,
      yOf: (diatonic) =>
          top + _topPad + _staffHeight - (diatonic - (4 * 7 + 2)) * _s / 2,
      left: 0,
      right: _lead - 14,
      size: size,
    );
    canvas
      ..save()
      ..translate(_lead, 0);
    _paintMusic(canvas, index, width - _lead, top, clefAt, cursor);
    canvas.restore();
    _lead = 0;
  }

  /// One system, with the drawn band under the music being played. The band is
  /// behind the notes but its place is known only once they are laid out, hence
  /// the recording.
  void _paintMusic(
    Canvas canvas,
    int index,
    double width,
    double top,
    List<Map<int, Clef>> clefAt,
    ({int index, double fraction})? cursor,
  ) {
    final system = systems[index];
    if (!palette.crafted ||
        cursor == null ||
        !system.measures.contains(cursor.index)) {
      _paintSystem(canvas, system, width, top, index == 0, clefAt, cursor);
      return;
    }
    final recorder = ui.PictureRecorder();
    final x = _paintSystem(
      Canvas(recorder),
      system,
      width,
      top,
      index == 0,
      clefAt,
      cursor,
    );
    final music = recorder.endRecording();
    if (x != null) {
      canvas.drawRRect(
        RRect.fromLTRBR(
          x - (_drumPage ? 1.1 : 1.2) * _s,
          top + _topPad - _washAbove * _s,
          x + (_drumPage ? 1.1 : 1.2) * _s,
          top + _systemHeight - _bottomPad + _washBelow * _s,
          const Radius.circular(8),
        ),
        Paint()..color = palette.accent.withValues(alpha: 0.2),
      );
    }
    canvas.drawPicture(music);
    music.dispose();
  }

  Clef _clefFor(
    Map<int, Clef> clefs,
    int staff, {
    List<Clef> changes = const [],
    int position = 0,
  }) =>
      clefInForce(clefs, changes, staff, position) ??
      // A clef-less percussion export still gets the percussion clef — the
      // treble default below would silently draw a G clef on a drum staff.
      _defaultClefFor(staff);

  /// The armature of a system from [x], and its width: the key in force at its
  /// [first] measure, not one document-wide value, so a piece that modulates
  /// shows the right signature on every line. When the key changes at this
  /// system's boundary, the header shows the change (cancelling naturals + the
  /// new signature).
  double _drawHeaderKey(Canvas canvas, int first, double x, _SystemLines at) {
    // No armature on a percussion staff — nor key-change naturals (change:
    // add-drum-notation-render): a declared `fifths` is an exporter leftover,
    // and engraving sharps or flats on a drum staff is wrong music.
    if (_isPercussion) return 0;
    final key = document.measures[first].keyFifths;
    final before = first > 0 ? document.measures[first - 1].keyFifths : key;
    double draw(double staff, bool bass) => before == key
        ? Smufl.drawKeySignature(canvas, x, staff, _s, key, bass, _ink)
        : Smufl.drawKeyChange(canvas, x, staff, _s, before, key, bass, _ink);
    final width = draw(at.treble, !_twoStaff && _soloStaff >= 2);
    if (_twoStaff) draw(at.bass, true);
    if (width > 0) {
      _record(
        Rect.fromLTRB(x, at.top, x + width, at.bottom),
        SymbolDescriptor.keySignature(fifths: key),
      );
    }
    return width;
  }

  /// The time signature the piece opens with, from [x], and its width.
  double _drawOpeningTime(Canvas canvas, double x, _SystemLines at) {
    final TimeSignature(:beats, :beatType) = openingTimeOf(document);
    double draw(double staff) =>
        Smufl.drawTimeSignature(canvas, x, staff, _s, beats, beatType, _ink);
    final width = draw(at.treble);
    if (_twoStaff) draw(at.bass);
    _record(
      Rect.fromLTRB(x, at.top, x + width, at.bottom),
      SymbolDescriptor.timeSignature(beats: beats, beatType: beatType),
    );
    return width;
  }

  /// The end of a measure at [x]; the [last] one, a thin line and a thick one.
  void _drawBarline(
    Canvas canvas,
    double x,
    double top,
    double bottom,
    Paint paint, {
    required bool last,
  }) {
    void line(double at, Paint paint) =>
        canvas.drawLine(Offset(at, top), Offset(at, bottom), paint);
    if (!last) return line(x, paint);
    line(x - 7, paint);
    line(
      x - 2,
      Paint()
        ..color = _ink
        ..strokeWidth = 4,
    );
  }

  /// Subtle wash behind the active measure (current-measure highlight): over
  /// the staff lines but under the glyphs, and only while a playhead exists.
  void _drawCurrentWash(Canvas canvas, Rect measure) {
    if (palette.crafted) {
      canvas.drawRRect(
        RRect.fromLTRBR(
          measure.left,
          measure.top - _washAbove * _s,
          measure.right,
          measure.bottom + _washBelow * _s,
          const Radius.circular(10),
        ),
        Paint()..color = palette.accent.withValues(alpha: 0.09),
      );
      return;
    }
    canvas.drawRect(
      Rect.fromLTRB(
        measure.left,
        measure.top - _s,
        measure.right,
        measure.bottom + _s,
      ),
      Paint()..color = palette.accent.withValues(alpha: 0.08),
    );
  }

  /// Draws one system and gives the abscissa of the playhead on it, if any.
  double? _paintSystem(
    Canvas canvas,
    System system,
    double width,
    double yTop,
    bool isFirst,
    List<Map<int, Clef>> clefAt,
    ({int index, double fraction})? cursor,
  ) {
    final trebleBottom = yTop + _topPad + _staffHeight;
    final bassBottom = trebleBottom + _interStaff + _staffHeight;
    final systemBottom = _twoStaff ? bassBottom : trebleBottom;
    final headerClefs = clefAt[system.measures.first];
    final words = _TextLanes(_s * 1.3);
    final arcs = _Arcs();

    final linePaint = Paint()
      ..color = palette.crafted
          ? palette.staffLine
          : palette.staffLine.withValues(alpha: 0.7)
      ..strokeWidth = Smufl.staffLineThickness * _s;
    final barPaint = Paint()
      ..color = palette.crafted ? palette.barLine : _ink.withValues(alpha: 0.7)
      ..strokeWidth = palette.crafted ? 1.6 : Smufl.thinBarlineThickness * _s;

    _drawStaffLines(canvas, trebleBottom, width, linePaint);
    if (_twoStaff) _drawStaffLines(canvas, bassBottom, width, linePaint);

    final systemTop = trebleBottom - _staffHeight;
    // Left system bracket connecting the grand staff (a single brace glyph does
    // not stretch cleanly, so a thick rounded bar is used instead).
    canvas.drawLine(
      Offset(1.2, systemTop),
      Offset(1.2, systemBottom),
      palette.crafted
          ? barPaint
          : (Paint()
              ..color = _ink.withValues(alpha: 0.8)
              ..strokeWidth = _s * 0.35
              ..strokeCap = StrokeCap.round),
    );
    if (palette.crafted) {
      final number = cachedLabel(
        '${system.measures.first + 1}',
        palette.words,
        16,
        palette.number,
      );
      number.paint(canvas, Offset(0, systemTop - 2 * _s - number.height * 0.8));
    }
    if (_twoStaff) {
      _record(
        Rect.fromLTRB(0, systemTop, _s * 0.8, systemBottom),
        const SymbolDescriptor.brace(),
      );
    }

    // --- Header: clef (in effect here), key signature, time signature. On a
    // collapsed single staff the lone staff carries the kept hand's clef. ---
    final topStaff = _twoStaff ? 1 : _soloStaff;
    _drawClef(
      canvas,
      _clefFor(headerClefs, topStaff),
      _s * 0.4,
      trebleBottom,
      _s,
    );
    if (_twoStaff) {
      _drawClef(canvas, _clefFor(headerClefs, 2), _s * 0.4, bassBottom, _s);
    }
    var hx = _s * 3.0; // after the clef

    final lines = (
      top: systemTop,
      treble: trebleBottom,
      bass: bassBottom,
      bottom: systemBottom,
    );
    hx += _drawHeaderKey(canvas, system.measures.first, hx, lines);
    if (isFirst) {
      hx += _drawOpeningTime(canvas, hx, lines);
    }
    final headerX = hx + _s * 0.6;

    // Measures justified to fill the line width after the header.
    final indices = system.measures;
    // A bar never gets less than its symbols need, unless the line is too narrow
    // for all of them.
    final widths = shareAbove(
      [
        for (final (k, idx) in indices.indexed)
          tightestBarWidth(document.measures[idx].columns) * _s +
              _leadOf(idx, isSystemFirst: k == 0),
      ],
      [for (final idx in indices) document.measures[idx].minWidth],
      width - headerX,
    );

    final ends = <({double x, double top, double bottom})>[];
    var x = headerX;
    double? cursorX; // set when the active measure is in this system
    for (var k = 0; k < indices.length; k++) {
      final idx = indices[k];
      final measure = document.measures[idx];
      final mWidth = widths[k];
      final bounds = Rect.fromLTRB(x, systemTop, x + mWidth, systemBottom);
      hitRects?.add((measure: idx, rect: bounds.translate(_lead, 0)));
      // Tint the measures of the active practice range, so the selection is
      // visible on the score itself.
      final range = practiceRange;
      if (range != null && idx >= range.start && idx <= range.end) {
        canvas.drawRect(
          palette.crafted
              ? Rect.fromLTRB(
                  bounds.left,
                  systemTop - _passageReach * _s,
                  bounds.right,
                  systemBottom + _passageReach * _s,
                )
              : bounds,
          Paint()..color = palette.practiceWash,
        );
        if (handles) {
          final top = systemTop - _passageReach * _s;
          final bottom = systemBottom + _passageReach * _s;
          if (idx == range.start) ends.add((x: x, top: top, bottom: bottom));
          if (idx == range.end) {
            ends.add((x: x + mWidth, top: top, bottom: bottom));
          }
        }
      }
      _drawBarline(
        canvas,
        x + mWidth,
        systemTop,
        systemBottom,
        barPaint,
        last: _drumPage && idx == document.measures.length - 1,
      );
      _record(
        Rect.fromLTRB(
          x + mWidth - _s * 0.4,
          systemTop,
          x + mWidth + _s * 0.4,
          systemBottom,
        ),
        const SymbolDescriptor.barLine(),
      );
      _drawMeasureRepeats(
        canvas,
        measure,
        x,
        mWidth,
        systemTop,
        systemBottom,
        trebleBottom,
        bassBottom,
      );
      final isCursorMeasure = cursor != null && cursor.index == idx;
      if (isCursorMeasure) _drawCurrentWash(canvas, bounds);
      // The cursor x comes back from _paintMeasure, which is the only place
      // that knows the measure's note columns — a clef/key change shifts them,
      // and they stop short of the closing bar. Placing the cursor by the raw
      // measure fraction instead put it beside the note it points at.
      final divPerMeasure = _divisionsOf(measure);
      final cx = _paintMeasure(
        canvas,
        measure,
        x,
        mWidth,
        divPerMeasure,
        trebleBottom,
        bassBottom,
        clefAt[idx],
        k == 0, // first measure of the system → clef already in the header
        k > 0 ? document.measures[indices[k - 1]].keyFifths : null,
        words,
        arcs,
        isCursorMeasure ? cursor.fraction * divPerMeasure : null,
      );
      if (cx != null) cursorX = cx;
      x += mWidth;
    }

    for (final end in ends) {
      _paintHandle(canvas, end.x, end.top, end.bottom);
    }

    // Playhead cursor, drawn over the system's staves.
    if (cursorX != null && !palette.crafted) {
      canvas.drawLine(
        Offset(cursorX, systemTop),
        Offset(cursorX, systemBottom),
        Paint()
          ..color = palette.accent
          ..strokeWidth = _s * 0.18
          ..strokeCap = StrokeCap.round,
      );
    }
    return cursorX;
  }

  /// Jump instructions engraved as words (D.C./D.S./Fine/To Coda), matched
  /// case-insensitively so the long-press help can explain them.
  static final RegExp _jumpWords = RegExp(
    r'\b(d\.?\s?c\.?|d\.?\s?s\.?|da capo|dal segno|fine|to coda|al coda)\b',
    caseSensitive: false,
  );

  /// Engraves the repeat notation of one measure (change: add-repeat-unrolling):
  /// repeat barlines (thick line + dots on the repeated side), the volta
  /// bracket + number, the measure-repeat `%` sign, and segno/coda signs —
  /// each recorded for the long-press help.
  void _drawMeasureRepeats(
    Canvas canvas,
    NotationMeasure measure,
    double x,
    double mWidth,
    double systemTop,
    double systemBottom,
    double trebleBottom,
    double bassBottom,
  ) {
    final r = measure.repeats;
    final thick = Paint()
      ..color = _ink
      ..strokeWidth = Smufl.thickBarlineThickness * _s;
    final thin = Paint()
      ..color = _ink.withValues(alpha: 0.85)
      ..strokeWidth = Smufl.thinBarlineThickness * _s * 1.3;

    void dots(double dx) {
      for (final base in [trebleBottom, if (_twoStaff) bassBottom]) {
        for (final dy in const [1.5, 2.5]) {
          canvas.drawCircle(
            Offset(dx, base - dy * _s),
            _s * 0.22,
            Paint()..color = _ink,
          );
        }
      }
    }

    if (r.forward) {
      // ‖: at the measure's left edge.
      canvas.drawLine(
        Offset(x + _s * 0.18, systemTop),
        Offset(x + _s * 0.18, systemBottom),
        thick,
      );
      dots(x + _s * 0.95);
      _record(
        Rect.fromLTRB(x - _s * 0.4, systemTop, x + _s * 1.4, systemBottom),
        const SymbolDescriptor.repeatBarline(forward: true),
      );
    }
    if (r.backwardTimes > 0) {
      // :‖ at the measure's right edge.
      final bx = x + mWidth;
      canvas.drawLine(
        Offset(bx - _s * 0.18, systemTop),
        Offset(bx - _s * 0.18, systemBottom),
        thick,
      );
      dots(bx - _s * 0.95);
      _record(
        Rect.fromLTRB(bx - _s * 1.4, systemTop, bx + _s * 0.4, systemBottom),
        const SymbolDescriptor.repeatBarline(forward: false),
      );
    }
    if (r.endingStart.isNotEmpty || r.endingStop || r.endingDiscontinue) {
      // Volta bracket segment over this measure; label on the start measure.
      final y = systemTop - _s * 1.6;
      canvas.drawLine(Offset(x, y), Offset(x + mWidth, y), thin);
      if (r.endingStart.isNotEmpty) {
        canvas.drawLine(Offset(x, y), Offset(x, y + _s * 1.1), thin);
        final label = '${r.endingStart.join('.')}.';
        _text(canvas, label, x + _s * 0.4, y + _s * 0.2, color: _ink);
        _record(
          Rect.fromLTRB(x, y - _s, x + mWidth, y + _s * 1.4),
          SymbolDescriptor.volta(label: label),
        );
      }
      if (r.endingStop) {
        canvas.drawLine(
          Offset(x + mWidth, y),
          Offset(x + mWidth, y + _s * 1.1),
          thin,
        );
      }
    }
    if (r.measureRepeatOf != null) {
      final cx = x + mWidth / 2;
      final cy = trebleBottom - 2 * _s;
      Smufl.draw(
        canvas,
        r.measureRepeatSlashes >= 2 ? Smufl.repeat2Bars : Smufl.repeat1Bar,
        cx,
        cy,
        _s,
        _ink,
        centerX: true,
      );
      _record(
        Rect.fromCenter(
          center: Offset(cx, cy),
          width: _s * 2.6,
          height: _s * 2.6,
        ),
        const SymbolDescriptor.measureRepeat(),
      );
    }
    if (r.segno || r.coda) {
      final gx = x + _s * 1.2;
      final gy = systemTop - _s * 1.8;
      Smufl.draw(
        canvas,
        r.segno ? Smufl.segno : Smufl.coda,
        gx,
        gy,
        _s * 1.1,
        _ink,
        centerX: true,
      );
      _record(
        Rect.fromCenter(
          center: Offset(gx, gy - _s * 0.7),
          width: _s * 2.2,
          height: _s * 2.6,
        ),
        r.segno
            ? const SymbolDescriptor.segno()
            : const SymbolDescriptor.coda(),
      );
    }
  }

  /// Draws a clef glyph for [clef] on the staff whose bottom line is at
  /// [staffBottom] (the clef sign sits on its `line`). [size] is the staff
  /// space it is placed with, [scale] shrinks the glyph on its line.
  void _drawClef(
    Canvas canvas,
    Clef clef,
    double x,
    double staffBottom,
    double size, {
    double scale = 1,
    bool isChange = false,
  }) {
    // G/F/C clefs sit on their declared `line`; the percussion clef is centred
    // on the middle line whatever line the file declares (its SMuFL origin is
    // the glyph's vertical centre).
    final baselineY = clef.sign == ClefSign.percussion
        ? staffBottom - 2 * size
        : staffBottom - (clef.line - 1) * size;
    Smufl.draw(
      canvas,
      Smufl.clef(clefSignLetter(clef.sign)),
      x,
      baselineY,
      size * scale,
      _ink,
    );
    _record(
      Rect.fromLTWH(
        x - 2,
        staffBottom - 4 * size - size,
        size * scale * 3.2,
        size * 6,
      ),
      SymbolDescriptor.clef(
        sign: clefSignLetter(clef.sign),
        isChange: isChange,
      ),
    );
  }

  /// Size of a clef written inside a bar, relative to the staff.
  static const double _innerClefScale = 0.7;

  /// Width of the widest clef glyph, in staff spaces at full size.
  static const double _clefWidth = 2.8;

  /// The visible clef changes written after the start of [measure].
  Iterable<Clef> _innerClefs(NotationMeasure measure, Map<int, Clef> opening) =>
      measure.clefs.where((c) {
        if (c.positionDivisions == 0 || !_showsStaff(c.staff)) return false;
        final before = _clefFor(
          opening,
          c.staff,
          changes: measure.clefs,
          position: c.positionDivisions - 1,
        );
        // A clef restated for no change is not engraved.
        return before.sign != c.sign || before.line != c.line;
      });

  /// How far what starts at [position] on [staff] reaches left of its column,
  /// clear space included, in staff spaces. Mirrors `extent_of` in the engine
  /// (`spacing.rs`), which reserved the room.
  double _leftReach(NotationMeasure measure, int staff, int position) {
    const clear = 0.25;
    final notes = measure.notes.where(
      (n) => n.staff == staff && n.positionDivisions == position,
    );
    double own(NoteEvent n) => n.accidental == null ? 0.0 : _accidentalOffset;
    final principals = notes.where((n) => !n.isGrace);
    final accidental = principals.map(own).fold(0.0, math.max);
    return clear +
        [
          for (final n in principals) n.isRest ? 0.64 : 0.59 + own(n),
          for (final n in notes)
            if (n.isGrace) accidental + 1.65 + 0.41 + own(n),
        ].fold(0.0, math.max);
  }

  /// From a clef written after the last note to the bar line, past the repeat
  /// sign if there is one, in staff spaces.
  double _innerClefToBarLine(NotationMeasure measure) =>
      0.4 + (measure.repeats.backwardTimes > 0 ? 1.2 : 0.0);

  void _drawStaffLines(
    Canvas canvas,
    double bottom,
    double width,
    Paint paint,
  ) {
    for (var i = 0; i < 5; i++) {
      final y = bottom - i * _s;
      canvas.drawLine(Offset(0, y), Offset(width, y), paint);
    }
  }

  /// The clef changes [measure] shows at its start; at the head of a line the
  /// header already carries them.
  List<Clef> _openingClefs(NotationMeasure measure, bool isSystemFirst) => [
    if (!isSystemFirst)
      for (final c in measure.clefs)
        if (c.positionDivisions == 0 && _showsStaff(c.staff)) c,
  ];

  double get _clefLead => _s * 2.6;

  /// Whether [measure] shows a key change at its start. Never on a percussion
  /// staff, even when the file declares a `fifths` change.
  bool _showsKeyChange(
    NotationMeasure measure,
    bool isSystemFirst,
    int? previousKeyFifths,
  ) =>
      !_isPercussion &&
      !isSystemFirst &&
      previousKeyFifths != null &&
      measure.keyFifths != previousKeyFifths;

  /// Width the clef and key changes of the measure at [idx] take before its
  /// first note.
  double _leadOf(int idx, {required bool isSystemFirst}) {
    final measure = document.measures[idx];
    final previousKey = idx > 0 ? document.measures[idx - 1].keyFifths : null;
    return (_openingClefs(measure, isSystemFirst).isEmpty ? 0.0 : _clefLead) +
        (_showsKeyChange(measure, isSystemFirst, previousKey)
            ? Smufl.keyChangeWidth(previousKey!, measure.keyFifths, _s)
            : 0.0);
  }

  /// Engraves one measure and returns the playhead's x inside it when
  /// [cursorDiv] falls in this measure (null otherwise) — mapped through the
  /// same note-column arithmetic as the heads, so the cursor lands *on* the
  /// note it points at rather than beside it.
  double? _paintMeasure(
    Canvas canvas,
    NotationMeasure measure,
    double measureX,
    double measureWidth,
    int divPerMeasure,
    double trebleBottom,
    double bassBottom,
    Map<int, Clef> clefs,
    bool isSystemFirst,
    int? previousKeyFifths,
    _TextLanes words,
    _Arcs arcs,
    double? cursorDiv,
  ) {
    double staffBottomOf(int staff) =>
        staff >= 2 && _twoStaff ? bassBottom : trebleBottom;

    // A mid-system clef change at the start of the bar is drawn there and
    // reserves space — only for staves that are shown (a collapsed staff draws
    // nothing).
    final openingClefs = _openingClefs(measure, isSystemFirst);
    final clefLead = openingClefs.isEmpty ? 0.0 : _clefLead;
    for (final c in openingClefs) {
      _drawClef(
        canvas,
        c,
        measureX + _s * 0.3,
        staffBottomOf(c.staff),
        _s * 0.9,
      );
    }

    // A mid-system key change (modulation): cancelling naturals + the new
    // signature, after any clef change, reserving space before the first note.
    var keyLead = 0.0;
    if (_showsKeyChange(measure, isSystemFirst, previousKeyFifths)) {
      final kx = measureX + _s * 0.3 + clefLead;
      final soloBass = !_twoStaff && _soloStaff >= 2;
      keyLead = Smufl.drawKeyChange(
        canvas,
        kx,
        trebleBottom,
        _s,
        previousKeyFifths!,
        measure.keyFifths,
        _twoStaff ? false : soloBass,
        _ink,
      );
      if (_twoStaff) {
        Smufl.drawKeyChange(
          canvas,
          kx,
          bassBottom,
          _s,
          previousKeyFifths,
          measure.keyFifths,
          true,
          _ink,
        );
      }
    }
    final lead = clefLead + keyLead + (_drumPage ? 1.4 * _s : 0);

    final columns = BarColumns(
      columns: measure.columns,
      length: divPerMeasure,
      left: measureX + lead,
      width: measureWidth - lead,
      staffSpace: _s,
    );
    final xForPosition = columns.xAt;
    // A rest that fills its measure is in the middle of it, between the bar lines
    // or after the clef and key drawn there.
    double restX(NoteEvent rest) => _fillsMeasure(rest, measure)
        ? measureX + (clefLead + keyLead + measureWidth) / 2
        : xForPosition(rest.positionDivisions);

    // Clefs written further inside the bar: the engine left room for them
    // between the columns.
    for (final c in _innerClefs(measure, clefs)) {
      final at = c.positionDivisions;
      final right = at >= divPerMeasure
          ? measureX + measureWidth - _innerClefToBarLine(measure) * _s
          : xForPosition(at) - _leftReach(measure, c.staff, at) * _s;
      _drawClef(
        canvas,
        c,
        right - _clefWidth * _innerClefScale * _s,
        staffBottomOf(c.staff),
        _s,
        scale: _innerClefScale,
        isChange: true,
      );
    }

    // The playhead rides the same column mapping as the note heads.
    final cursorX = cursorDiv == null ? null : xForPosition(cursorDiv);
    // A long note still sounding is not one to play again: only the last ones
    // reached are outlined.
    var lastOnset = 0;
    if (cursorDiv != null) {
      for (final n in measure.notes) {
        if (!n.isRest &&
            n.positionDivisions <= cursorDiv &&
            n.positionDivisions > lastOnset &&
            _showsStaff(n.staff)) {
          lastOnset = n.positionDivisions;
        }
      }
    }

    for (final dir in measure.directions) {
      final x = xForPosition(dir.positionDivisions);
      switch (dir.kind) {
        case DirectionKind_Words(:final field0):
          // Stack overlapping words onto separate rows above the staff.
          final w = _textWidth(field0, _s * 1.05, italic: true);
          final baseY = trebleBottom - _staffHeight - _s * 1.8;
          final y = words.yFor(x, w + _s * 0.6, baseY);
          _text(canvas, field0, x, y, italic: true, color: palette.number);
          // Jump instructions (D.C./D.S./Fine/To Coda) get a help entry: a
          // beginner meeting "D.C. al Fine" deserves an explanation.
          if (_jumpWords.hasMatch(field0)) {
            _record(
              Rect.fromLTWH(x, y - _s * 1.2, w + _s * 0.6, _s * 2.0),
              SymbolDescriptor.jump(words: field0),
            );
          }
        case DirectionKind_Dynamics(:final field0):
          // Dynamics sit a little below note-head size (≈ 0.78 staff spaces).
          Smufl.draw(
            canvas,
            Smufl.dynamics(field0),
            x,
            trebleBottom + _s * 2.2,
            _s * 0.78,
            palette.crafted ? _ink : palette.accent,
          );
          _record(
            Rect.fromLTWH(
              x - _s * 0.3,
              trebleBottom + _s * 1.3,
              _s * 2.2,
              _s * 1.6,
            ),
            SymbolDescriptor.dynamics(token: field0),
          );
        case DirectionKind_Wedge():
        case DirectionKind_Metronome():
          break;
      }
    }

    // Grouped before any hand or kit filter, so a group whose end is hidden
    // never picks up the notes of the next one.
    final beamGroups = [
      for (final notes in beamGroupsOf(
        measure.notes.where((n) => _drumPage || !n.isChord),
        member: (n) => (
          beams: n.beams,
          staff: n.staff,
          voice: n.voice,
          onset: n.positionDivisions,
          isGrace: n.isGrace,
          isChord: n.isChord,
        ),
      ))
        _BeamGroup(notes),
    ];
    final beamGroupOf = Map<NoteEvent, _BeamGroup>.identity();
    for (final group in beamGroups) {
      for (final n in group.members) {
        beamGroupOf[n] = group;
      }
    }
    // From every written note and rest, so that a hidden one moves no number.
    final tuplets = [
      for (final group in tupletGroupsOf(measure.notes))
        (group: group, drawn: _TupletAcc(group.actual)),
    ];
    final tupletOf = Map<NoteEvent, _TupletAcc>.identity();
    for (final (:group, :drawn) in tuplets) {
      for (final n in group.members) {
        tupletOf[n] = drawn;
      }
    }

    // Percussion (change: add-drum-notation-render): whether this measure
    // engraves both voices — the per-voice rest displacement applies only
    // then — and the head columns already engraved, for the shared-onset
    // offsetting rule.
    final percTwoVoice =
        _isPercussion &&
        {
              for (final n in measure.notes)
                if (!_isHiddenRest(n)) n.voice,
            }.length >
            1;
    final drawnHeads = <(num, int)>{};
    // Stems wait until every head is placed, and rests until the stems are.
    final stems = <_Stems>[];
    final rests = <NoteEvent>[];
    final occupied = <Rect>[];
    // The heads that carry an ornament sign, drawn last, over everything.
    final ornamented = <({NoteOrnament ornament, int staff, Offset head})>[];
    final struckNow = StruckChords();
    final chords = {
      for (final n in measure.notes)
        if (n.isChord) (n.staff, n.voice, n.positionDivisions),
    };
    // Staff and position of the principals that carry an accidental, which a
    // grace note steps over.
    final altered = {
      for (final n in measure.notes)
        if (!n.isGrace && n.accidental != null) (n.staff, n.positionDivisions),
    };

    for (final note in measure.notes) {
      // Collapse the unselected hand: skip every glyph on a hidden staff.
      if (!_showsStaff(note.staff)) continue;
      // A percussion score never collapses its lone staff — the hand filter
      // hides events by the hands/feet voice convention instead.
      if (_isPercussion && !_showsPercussionEvent(note)) continue;
      final staffBottom = staffBottomOf(note.staff);
      // A grace note shares its principal's position (it occupies no musical
      // time): engrave it smaller, offset left of the principal's column,
      // instead of drawing both full-size on the same spot.
      final glyphScale = note.isGrace ? 0.7 : 1.0;
      var x = xForPosition(note.positionDivisions);
      if (note.isGrace) {
        x -= Smufl.noteheadWidth * _s * 1.4;
        if (altered.contains((note.staff, note.positionDivisions))) {
          x -= _accidentalOffset * _s;
        }
      }

      if (_isHiddenRest(note)) {
        tupletOf[note]?.addRest(x);
        continue;
      }
      if (note.isRest && !_isPercussion) {
        rests.add(note);
        tupletOf[note]?.addRest(x);
        continue;
      }
      if (note.isRest) {
        // As drawn, the foot keeps silent without a sign while the hands play.
        if (_drumPage && percTwoVoice && note.voice >= 2) continue;
        // In a two-voice percussion measure a rest is displaced by voice —
        // voice 1 above the middle line, voice 2 below — clear of the other
        // voice's material; single-voice measures keep the midline.
        final sign = _restGlyph(note, measure);
        final restY =
            staffBottom +
            (restStand(sign) - 2) * _s +
            _percRestOffset(percTwoVoice, note.voice);
        _drawRest(canvas, note, sign, restX(note), restY);
        tupletOf[note]?.addRest(x);
        continue;
      }
      final pitch = note.pitch;
      final unpitched = note.unpitched;
      if (pitch == null && unpitched == null) continue;

      final clef = _clefFor(
        clefs,
        note.staff,
        changes: measure.clefs,
        position: note.positionDivisions,
      );
      // An unpitched note is placed by its WRITTEN position — display step and
      // octave under the treble mapping — never by the General MIDI number
      // (a sound identity, not a position); a note whose number is unresolved
      // still engraves at its written position.
      final diatonic = pitch != null
          ? pitch.octave * 7 + (_stepOrder[pitch.step] ?? 0)
          : unpitched!.displayOctave * 7 +
                (_stepOrder[unpitched.displayStep] ?? 0);
      final y = staffBottom - (diatonic - _clefBottomDiatonic(clef)) * (_s / 2);
      // Shared onsets: when two voices strike the same instant on the same
      // staff position, the second head steps right so neither is hidden.
      if (_isPercussion &&
          !drawnHeads.add((note.positionDivisions, diatonic))) {
        x += Smufl.noteheadWidth * _s * 1.1;
      }
      // Two heads one step apart do not stand on each other: the upper one
      // goes to the other side of the stem they share.
      final columnX = x;
      if (_drumPage && _touchesHeadBelow(measure, note, diatonic)) {
        x += Smufl.noteheadWidth * _s;
      }
      _drawLedgerLines(canvas, x, y, staffBottom);
      // Ledger lines are drawn when the head sits off the staff; record the gap
      // so a press on one is explained rather than swallowed.
      if (y > staffBottom + _s * 0.5 || y < staffBottom - 4 * _s - _s * 0.5) {
        final edge = y > staffBottom ? staffBottom : staffBottom - 4 * _s;
        _record(
          Rect.fromLTRB(
            x - _s * 1.1,
            y < edge ? y : edge,
            x + _s * 1.1,
            y < edge ? edge : y,
          ),
          const SymbolDescriptor.ledgerLine(),
        );
      }

      // Note heads are coloured by hand (right = blue, left = amber); on a
      // percussion score by hands/feet — split by the voice convention with
      // the single-voice GM fallback (`hand-color-coding`) — so a kick at F4
      // carries the same amber its bar carries in the cascade. The note at
      // the playhead is emphasised: green once its pitch is held ("correct"),
      // otherwise a brighter tint of its hand colour.
      final isLeft = _isPercussion
          ? isFootEvent(
              voice: note.voice,
              gmNumber: unpitched?.gmNumber,
              multiVoice: _percMultiVoice,
            )
          : note.staff >= 2;
      final handColor = isLeft ? palette.handLeft : palette.handRight;
      final soundId = pitch != null
          ? _midiOf(pitch)
          : (unpitched!.gmNumber ?? -1);
      final isAtPlayhead =
          cursorDiv != null &&
          note.positionDivisions <= cursorDiv &&
          cursorDiv < note.positionDivisions + note.durationDivisions;
      final headColor = isAtPlayhead
          ? _playheadHeadColor(soundId, handColor)
          : handColor;

      // Note head, centred on x.
      final headLeft = x - Smufl.noteheadWidth * _s * glyphScale / 2;
      Smufl.draw(
        canvas,
        _headGlyph(note),
        headLeft,
        y,
        _s * glyphScale,
        headColor,
      );
      if (palette.crafted &&
          !_isPercussion &&
          isAtPlayhead &&
          note.positionDivisions >= lastOnset &&
          // Held from the note before it, not struck again.
          !note.tieStop) {
        struckNow.add(
          note.staff,
          Offset(x, y),
          altered: note.accidental != null,
          held: activeNotes.contains(soundId),
        );
      }
      // The conventional open mark on an open hi-hat stroke (GM 46, the
      // bridged xOpen class): a small circle above the x head, keeping the
      // open/closed distinction readable as it is in the cascade.
      if (unpitched?.headClass == HeadClass.xOpen && !_drumPage) {
        canvas.drawCircle(
          Offset(x, y - _s * 1.6),
          _s * 0.32,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = Smufl.stemThickness * _s * 1.4
            ..color = headColor,
        );
      }
      occupied.add(
        Rect.fromCenter(
          center: Offset(x, y),
          width: Smufl.noteheadWidth * _s,
          height: _s,
        ),
      );
      _record(
        Rect.fromCenter(
          center: Offset(x, y),
          width: Smufl.noteheadWidth * _s * 1.5,
          height: _s * 1.7,
        ),
        SymbolDescriptor.note(
          pitch: soundId,
          diatonic: diatonic,
          clefSign: clefSignLetter(clef.sign),
          staff: note.staff,
          noteType: note.noteType,
          dots: note.dots,
          isGrace: note.isGrace,
        ),
      );

      if (NoteOrnament.of(note) case final ornament?) {
        ornamented.add((
          ornament: ornament,
          staff: note.staff,
          head: Offset(x, y),
        ));
      }
      if (note.accidental != null) {
        final glyph = Smufl.accidental(note.accidental!);
        if (glyph != null) {
          final left = headLeft - _s * _accidentalOffset;
          Smufl.draw(canvas, glyph, left, y, _s, _ink);
          occupied.add(Rect.fromLTWH(left, y - _s * 1.4, _s, _s * 2.8));
          _record(
            Rect.fromLTWH(
              headLeft - _s * 1.7,
              y - _s * 1.4,
              _s * 1.4,
              _s * 2.6,
            ),
            SymbolDescriptor.accidental(token: note.accidental!),
          );
        }
      }
      _drawDots(canvas, x, y, note.dots);
      if (note.dots > 0) {
        _record(
          Rect.fromLTWH(
            x + Smufl.noteheadWidth * _s / 2,
            y - _s * 0.6,
            _s * (0.4 + note.dots * 0.5),
            _s * 1.2,
          ),
          const SymbolDescriptor.augmentationDot(),
        );
      }

      // Ties (same-pitch) and slurs (phrase), connecting to a stored start.
      // An unpitched tie keys on the resolved sound + written position — the
      // distinct key space keeps it from ever pairing with a pitched chain.
      final headR = Smufl.noteheadWidth * _s / 2;
      final tieKey = pitch != null
          ? '${note.staff}_${note.voice}_${pitch.step}'
                '${pitch.octave}_${pitch.alter}'
          : '${note.staff}_${note.voice}_u${unpitched!.gmNumber}_$diatonic';
      if (note.tieStop) {
        final start = arcs.takeTie(tieKey);
        if (start != null) _drawTie(canvas, start, Offset(x - headR, y));
      }
      if (note.tieStart) arcs.putTie(tieKey, Offset(x + headR, y));

      final slurKey = '${note.staff}_${note.voice}';
      arcs.observeSlur(slurKey, y); // track the phrase's highest note
      if (note.slurStop) {
        final s = arcs.popSlur(slurKey);
        if (s != null) _drawSlur(canvas, s.start, Offset(x, y), s.minY);
      }
      if (note.slurStart) arcs.pushSlur(slurKey, Offset(x, y));

      // Stem + beam grouping (chord members share the principal note's stem).
      // Whole-figure heads (oval or x form) carry no stem. Stems follow the
      // file's explicit <stem> first; a bare percussion note defaults to the
      // voice convention — voice 1 (hands) up, voice 2 (feet) down.
      final headGlyph = _headGlyph(note);
      if (headGlyph != Smufl.noteheadWhole &&
          headGlyph != Smufl.noteheadXWhole &&
          (!note.isChord || (_drumPage && beamGroupOf[note] != null))) {
        final midY = staffBottom - 2 * _s;
        final up = _stemUp(note, y, midY);
        final n = _Note(columnX, y, up, note, glyphScale);
        final group = beamGroupOf[note];
        group?.shown.add(n);
        // Under a cross-staff beam the tuplet number is drawn with the beam.
        final tuplet = tupletOf[note];
        if (tuplet != null) {
          tuplet.add(x, y, up: up, beamed: note.beams.isNotEmpty);
          if (group != null &&
              group.crossesStaves &&
              !group.tuplets.contains(tuplet)) {
            group.tuplets.add(tuplet..withBeam = true);
          }
        }
        if (group == null) {
          stems.add(
            _Stems([
              _drumPage ? _throughColumn(canvas, measure, n, staffBottom) : n,
            ], up),
          );
        }
      }

      final lyric = note.lyric;
      if (lyric != null) {
        _text(
          canvas,
          lyric.text,
          x - _s,
          staffBottom + _s * 1.6,
          size: _s * 1.05,
          color: _ink,
        );
      }
    }
    for (final group in beamGroups) {
      if (group.shown.isNotEmpty) stems.add(_stemsOf(group));
    }
    _separateFacingStems(stems, chords);
    for (final s in stems) {
      _drawStems(canvas, s);
      occupied.addAll(_inkOf(s));
    }
    if (_drumPage) {
      _markOpenStrokes(
        canvas,
        measure,
        stems,
        staffBottom: trebleBottom,
        xAt: xForPosition,
      );
    }
    if (drums case final count? when _drumPage && cursorDiv != null) {
      count.paintCount(
        canvas,
        palette,
        beats: measure.time.beats,
        beatType: measure.time.beatType,
        baseline: trebleBottom + 4.4 * _s,
        xAt: (share) => xForPosition(share * divPerMeasure),
        page: true,
        now: cursorDiv / divPerMeasure,
      );
    }
    for (final (group: _, :drawn) in tuplets) {
      if (!drawn.withBeam) _drawTuplet(canvas, drawn);
    }
    _drawRests(canvas, measure, rests, stems, occupied, (n) {
      final staffBottom = n.staff >= 2 && _twoStaff ? bassBottom : trebleBottom;
      return Offset(restX(n), staffBottom - 2 * _s);
    });
    for (final (:ornament, :staff, :head) in ornamented) {
      final kind = ornament.kind;
      final x = head.dx + .15 * _s;
      final staffTop = staffBottomOf(staff) - _staffHeight;
      // What stands over the staff above belongs to it.
      final own = [
        for (final ink in occupied)
          if (staffTop == trebleBottom - _staffHeight ||
              ink.top > trebleBottom + _s)
            ink,
      ];
      final baseline = ornamentBaseline(
        kind,
        x: x,
        headY: head.dy,
        noteTop: [
          for (final ink in own)
            if (ink.left <= head.dx + .8 * _s && ink.right >= head.dx - .8 * _s)
              ink.top,
        ].fold(head.dy, math.min),
        staffTop: staffTop,
        around: own,
        staffSpace: _s,
      );
      drawOrnament(canvas, kind, x, baseline, _s, _ink);
      _record(
        ornamentInk(kind, x, baseline, _s),
        SymbolDescriptor.ornament(ornament: ornament),
      );
    }
    struckNow.paint(canvas, _s, palette.accent);
    return cursorX;
  }

  /// A rest the file does not print: it takes its time and nothing else.
  static bool _isHiddenRest(NoteEvent n) => n.isRest && n.isHidden;

  void _drawRest(
    Canvas canvas,
    NoteEvent rest,
    String sign,
    double x,
    double y,
  ) {
    Smufl.draw(canvas, sign, x, y, _s, _ink, centerX: true);
    _record(
      restPressZone(sign, Offset(x, y), _s),
      SymbolDescriptor.rest(noteType: rest.noteType),
    );
    final dots = drawRestDots(canvas, sign, Offset(x, y), _s, rest.dots, _ink);
    if (dots != null) _record(dots, const SymbolDescriptor.augmentationDot());
  }

  /// Draws the [rests] of a measure, each in the [middleOf] its staff unless
  /// another voice is active there meanwhile: it then moves to its own voice's
  /// side, clear of everything [occupied]. Voices resting together share one
  /// sign.
  void _drawRests(
    Canvas canvas,
    NotationMeasure measure,
    List<NoteEvent> rests,
    List<_Stems> stems,
    List<Rect> occupied,
    Offset Function(NoteEvent) middleOf,
  ) {
    bool same(NoteEvent a, NoteEvent b) =>
        a.staff == b.staff &&
        a.positionDivisions == b.positionDivisions &&
        a.durationDivisions == b.durationDivisions &&
        (a.noteType == b.noteType ||
            (_fillsMeasure(a, measure) && _fillsMeasure(b, measure)));
    for (final (i, rest) in rests.indexed) {
      if (rests.take(i).any((r) => same(r, rest))) continue;
      final voices = {
        for (final r in rests)
          if (same(r, rest)) r.voice,
      };
      final shared = measure.notes.any(
        (n) =>
            n.staff == rest.staff &&
            !n.isGrace &&
            !_isHiddenRest(n) &&
            !voices.contains(n.voice) &&
            n.positionDivisions <
                rest.positionDivisions + rest.durationDivisions &&
            rest.positionDivisions < n.positionDivisions + n.durationDivisions,
      );
      final sign = _restGlyph(rest, measure);
      final place = middleOf(rest).translate(0, restStand(sign) * _s);
      final glyph = restInk(sign, place, _s, dots: rest.dots);
      final offset = shared
          ? clearRestOffset(
              // In the middle of its measure it falls beside a note: more air.
              glyph: _fillsMeasure(rest, measure)
                  ? glyph.inflate(_s * .2)
                  : glyph,
              side: _restSide(rest, measure, stems),
              occupied: occupied,
              staffSpace: _s,
            )
          : 0;
      occupied.add(glyph.translate(0, offset * _s));
      final y = place.dy + offset * _s;
      _drawRest(canvas, rest, sign, place.dx, y);
      // A whole or half rest hangs from, or sits on, a line of its own when it
      // leaves the staff.
      if ((offset + restStand(sign)).abs() > 2 &&
          (sign == Smufl.restWhole || sign == Smufl.restHalf)) {
        canvas.drawLine(
          Offset(place.dx - _s, y),
          Offset(place.dx + _s, y),
          Paint()
            ..color = palette.staffLine.withValues(alpha: 0.8)
            ..strokeWidth = Smufl.legerLineThickness * _s,
        );
      }
    }
  }

  /// The side of a rest's voice: the one its nearest note's stem points to, or
  /// by voice order when it has no note in the measure.
  RestSide _restSide(
    NoteEvent rest,
    NotationMeasure measure,
    List<_Stems> stems,
  ) {
    _Note? nearest;
    int distance(_Note n) =>
        (n.note.positionDivisions - rest.positionDivisions).abs();
    for (final n in stems.expand((s) => s.notes)) {
      if (n.note.staff != rest.staff || n.note.voice != rest.voice) continue;
      if (nearest == null || distance(n) < distance(nearest)) nearest = n;
    }
    final up =
        nearest?.up ??
        !measure.notes.any(
          (n) =>
              n.staff == rest.staff &&
              n.voice < rest.voice &&
              !_isHiddenRest(n),
        );
    return up ? RestSide.above : RestSide.below;
  }

  /// Draws a tuplet's number (e.g. "3") centred over/under its note group, with
  /// a bracket when the group is not beamed (the beam already implies grouping).
  /// A beam running between the staves carries the number at [kneeY].
  /// How far under a beam its number stands, clear of the beam as drawn.
  double get _tupletBelow => palette.crafted ? 1.9 : 0.8;

  void _drawTuplet(Canvas canvas, _TupletAcc acc, {double? kneeY}) {
    if (acc.ys.isEmpty) return;
    final cx = (acc.xs.first + acc.xs.last) / 2;
    final double y;
    if (kneeY != null) {
      y = kneeY + (acc.up ? -1.6 : _tupletBelow) * _s;
    } else if (acc.up) {
      var top = acc.ys.first;
      for (final v in acc.ys) {
        if (v < top) top = v;
      }
      y = top - (_stemLen + 1.6) * _s;
    } else {
      var bot = acc.ys.first;
      for (final v in acc.ys) {
        if (v > bot) bot = v;
      }
      y = bot + (_stemLen + _tupletBelow) * _s;
    }
    // Tuplet numbers are drawn smaller than note heads (≈ 0.6 staff spaces).
    Smufl.draw(
      canvas,
      Smufl.tupletNumber(acc.actual),
      cx,
      y,
      _s * 0.6,
      _ink,
      centerX: true,
    );
    _record(
      Rect.fromLTRB(acc.xs.first, y - _s, acc.xs.last, y + _s),
      SymbolDescriptor.tuplet(actual: acc.actual),
    );

    if (!acc.allBeamed && acc.xs.length >= 2) {
      final x0 = acc.xs.first;
      final x1 = acc.xs.last;
      final gap = _s * 0.9;
      final hook = acc.up ? _s * 0.5 : -_s * 0.5;
      final paint = Paint()
        ..color = _ink
        ..strokeWidth = Smufl.stemThickness * _s;
      canvas.drawLine(Offset(x0, y), Offset(cx - gap, y), paint);
      canvas.drawLine(Offset(cx + gap, y), Offset(x1, y), paint);
      canvas.drawLine(Offset(x0, y), Offset(x0, y + hook), paint);
      canvas.drawLine(Offset(x1, y), Offset(x1, y + hook), paint);
    }
  }

  Paint get _arcPaint => Paint()
    ..color = palette.crafted ? palette.slur : _ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = _s * 0.13
    ..strokeCap = StrokeCap.round;

  /// A short tie between two same-pitch heads, curving below (belly down).
  void _drawTie(Canvas canvas, Offset a, Offset b) {
    final ctrl = Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2 + _s * 1.0);
    canvas.drawPath(
      Path()
        ..moveTo(a.dx, a.dy)
        ..quadraticBezierTo(ctrl.dx, ctrl.dy, b.dx, b.dy),
      _arcPaint,
    );
    _record(
      Rect.fromLTRB(a.dx, a.dy - _s * 0.4, b.dx, ctrl.dy + _s * 0.4),
      const SymbolDescriptor.tie(),
    );
  }

  /// A phrase slur from the first to the last note, arcing above the whole
  /// phrase: the control point is placed so the curve clears the highest note
  /// ([minY]) seen while the slur was open.
  void _drawSlur(Canvas canvas, Offset a, Offset b, double minY) {
    final cx = (a.dx + b.dx) / 2;
    // Longer phrases bulge a little more so the arc stays clear of the notes.
    final clearance = _s * 1.4 + (b.dx - a.dx).abs() * 0.05;
    // Quadratic midpoint y = 0.25*(a.y+b.y) + 0.5*ctrlY; solve so it sits at
    // minY - clearance (above the highest note head).
    final ctrlY = 2 * (minY - clearance) - 0.5 * (a.dy + b.dy);
    canvas.drawPath(
      Path()
        ..moveTo(a.dx, a.dy)
        ..quadraticBezierTo(cx, ctrlY, b.dx, b.dy),
      _arcPaint,
    );
    // The quadratic's apex is halfway to the control point; band the arc there.
    final apexY = 0.25 * (a.dy + b.dy) + 0.5 * ctrlY;
    _record(
      Rect.fromLTRB(
        a.dx,
        apexY - _s * 0.5,
        b.dx,
        (a.dy > b.dy ? a.dy : b.dy) + _s * 0.3,
      ),
      const SymbolDescriptor.slur(),
    );
  }

  /// Diatonic value of a clef's bottom staff line. The clef sign sits on its
  /// `line` (G→G4, F→F3, C→C4); each staff line is two diatonic steps apart.
  /// The percussion staff maps written positions exactly as a treble
  /// (G, line 2) staff — the MusicXML convention for unpitched display
  /// placement — regardless of the file's declared clef line.
  int _clefBottomDiatonic(Clef clef) {
    if (clef.sign == ClefSign.percussion) return 4 * 7 + 2; // E4, as treble
    final refOnLine = switch (clef.sign) {
      ClefSign.f => 3 * 7 + 3, // F3
      ClefSign.c => 4 * 7 + 0, // C4
      _ => 4 * 7 + 4, // G4
    };
    return refOnLine - (clef.line - 1) * 2;
  }

  /// Written height of an unpitched note, in steps.
  static int _stepOf(NoteEvent n) =>
      n.unpitched!.displayOctave * 7 +
      (_stepOrder[n.unpitched!.displayStep] ?? 0);

  /// The pieces struck together by one limb with [note].
  static Iterable<NoteEvent> _column(NotationMeasure measure, NoteEvent note) =>
      measure.notes.where(
        (n) =>
            n.unpitched != null &&
            !n.isGrace &&
            n.voice == note.voice &&
            n.positionDivisions == note.positionDivisions,
      );

  static bool _touchesHeadBelow(
    NotationMeasure measure,
    NoteEvent note,
    int step,
  ) =>
      !note.isGrace &&
      _column(measure, note).any((n) => _stepOf(n) == step - 1);

  /// Runs the stem of [n] through every piece struck with it, and gives the
  /// head its tip starts from.
  _Note _throughColumn(
    Canvas canvas,
    NotationMeasure measure,
    _Note n,
    double staffBottom,
  ) {
    if (n.note.isGrace) return n;
    final ys = [
      for (final o in _column(measure, n.note))
        staffBottom - (_stepOf(o) - (4 * 7 + 2)) * _s / 2,
    ];
    final tip = ys.reduce(n.up ? math.min : math.max);
    final tail = ys.reduce(n.up ? math.max : math.min);
    final reaching = _Note(n.x, tip, n.up, n.note, n.scale);
    if (tail != tip) {
      canvas.drawLine(
        _stemAnchor(_Note(n.x, tail, n.up, n.note, n.scale)),
        _stemAnchor(reaching),
        _stemPaint,
      );
    }
    return reaching;
  }

  /// The open hi-hat is marked above everything struck with it, stem included.
  void _markOpenStrokes(
    Canvas canvas,
    NotationMeasure measure,
    List<_Stems> stems, {
    required double staffBottom,
    required double Function(num) xAt,
  }) {
    final marked = <(int, int)>{};
    for (final note in measure.notes) {
      if (note.unpitched?.headClass != HeadClass.xOpen ||
          note.isGrace ||
          !_showsPercussionEvent(note) ||
          !marked.add((note.voice, note.positionDivisions))) {
        continue;
      }
      final stem = stems
          .where(
            (s) =>
                s.up &&
                s.notes.any(
                  (n) =>
                      n.note.voice == note.voice &&
                      n.note.positionDivisions == note.positionDivisions,
                ),
          )
          .firstOrNull;
      final highest = _column(measure, note).map(_stepOf).reduce(math.max);
      final top = stem != null
          ? _tipOf(stem) -
                (stem.notes.length == 1
                    ? Smufl.flagOvershoot(stem.mostBeams) * _s
                    : 0)
          : staffBottom - ((highest - (4 * 7 + 2)) / 2 + 0.6) * _s;
      final mark = Offset(xAt(note.positionDivisions), top - 0.95 * _s);
      canvas.drawCircle(
        mark,
        0.36 * _s,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.3, 0.11 * _s)
          ..color = _ink,
      );
      _record(
        Rect.fromCircle(center: mark, radius: 0.5 * _s),
        const SymbolDescriptor.openHiHat(),
      );
    }
  }

  /// Stems, flags and beams.
  Color get _stemInk => palette.crafted ? palette.stem : _ink;

  Paint get _stemPaint => Paint()
    ..color = _stemInk
    ..strokeWidth = Smufl.stemThickness * _s
    ..strokeCap = StrokeCap.round;

  /// Stem-attachment point on the note head for the given direction.
  Offset _stemAnchor(_Note n) {
    final s = _s * n.scale;
    return n.up
        ? Offset(
            n.x - Smufl.noteheadWidth * s / 2 + Smufl.stemUpAnchorX * s,
            n.y - Smufl.stemUpAnchorY * s,
          )
        : Offset(
            n.x - Smufl.noteheadWidth * s / 2 + Smufl.stemDownAnchorX * s,
            n.y - Smufl.stemDownAnchorY * s,
          );
  }

  /// The stems of a beamed group's shown notes. A group on both staves whose
  /// stems face each other is beamed between them.
  _Stems _stemsOf(_BeamGroup beamGroup) {
    final group = beamGroup.shown;
    final up = group.first.up;
    if (group.every((n) => n.note.staff == group.first.note.staff)) {
      return _Stems(group, up, tuplets: beamGroup.tuplets);
    }
    final kneeY = kneeBeamY(
      [for (final n in group) Offset(n.x, n.y)],
      [for (final n in group) n.up],
      _s,
    );
    return _Stems(
      kneeY != null
          ? group
          // Without room between the staves every stem takes the first one's
          // side.
          : [for (final n in group) _Note(n.x, n.y, up, n.note, n.scale)],
      up,
      kneeY: kneeY,
      tuplets: beamGroup.tuplets,
    );
  }

  /// Y the stems reach: their beam, or the tip of a lone stem.
  double _tipOf(_Stems stems) {
    if (stems.kneeY case final kneeY? when stems.notes.length > 1) return kneeY;
    final length =
        ((_drumPage && !stems.up ? _footStemLen : _stemLen) -
            stems.shortening) *
        _s *
        (stems.notes.length == 1 ? stems.notes.single.scale : 1.0);
    final anchors = stems.notes.map((n) => _stemAnchor(n).dy);
    return stems.up
        ? anchors.reduce(math.min) - length
        : anchors.reduce(math.max) + length;
  }

  /// Keeps the beams and flags of two voices apart when they reach for each
  /// other, one hanging from above and one rising from below: both stems get
  /// shorter. When that is not enough, both keep their length.
  void _separateFacingStems(List<_Stems> all, Set<(int, int, int)> chords) {
    // A flag needs most of the stem, and a chord may reach along it.
    double limit(_Stems s) {
      if (s.notes.any(
        (n) =>
            n.scale != 1 ||
            chords.contains((
              n.note.staff,
              n.note.voice,
              n.note.positionDivisions,
            )),
      )) {
        return 0;
      }
      if (s.kneeY != null) return 0;
      final beams = s.mostBeams;
      if (s.notes.length == 1 && beams > 0) return 0.4;
      // Further beams need the stem for themselves.
      return math.max(0, 1.25 - math.max(0, beams - 2) * beamStep);
    }

    for (final hanging in all.where((s) => !s.up && s.kneeY == null)) {
      for (final rising in all.where((s) => s.up && s.kneeY == null)) {
        final lowest = hanging.notes.map((n) => n.y).reduce(math.max);
        final highest = rising.notes.map((n) => n.y).reduce(math.min);
        if (lowest >= highest) continue;
        final a = _spanOf(hanging), b = _spanOf(rising);
        if (a.right < b.left || b.right < a.left) continue;
        const clearance = 0.8;
        final missing = (_tipOf(hanging) - _tipOf(rising)) / _s + clearance;
        if (missing <= 0) continue;
        final shares = shareShortening(
          missing,
          limit(hanging) - hanging.shortening,
          limit(rising) - rising.shortening,
        );
        if (shares == null) continue;
        hanging.shortening += shares.$1;
        rising.shortening += shares.$2;
      }
    }
  }

  /// Horizontal reach of the stems' beam or flag.
  ({double left, double right}) _spanOf(_Stems stems) {
    final left = _stemAnchor(stems.notes.first).dx;
    final right = stems.notes.length > 1
        ? _stemAnchor(stems.notes.last).dx
        : left + (stems.mostBeams > 0 ? 1.1 * _s : 0);
    return (left: left - 0.1 * _s, right: right + 0.1 * _s);
  }

  /// Ink of the stems with their beam or flag.
  Iterable<Rect> _inkOf(_Stems stems) sync* {
    final tip = _tipOf(stems);
    for (final n in stems.notes) {
      final anchor = _stemAnchor(n);
      yield Rect.fromLTRB(
        anchor.dx - 0.1 * _s,
        math.min(anchor.dy, tip),
        anchor.dx + 0.1 * _s,
        math.max(anchor.dy, tip),
      );
    }
    final beams = stems.mostBeams;
    if (beams == 0) return;
    final (:left, :right) = _spanOf(stems);
    // Beams stack toward the heads; a flag runs most of the stem.
    final lone = stems.notes.length == 1;
    final depth = (lone ? 3 : beamStep * beams) * _s;
    final past = (0.25 + (lone ? Smufl.flagOvershoot(beams) : 0)) * _s;
    yield stems.up
        ? Rect.fromLTRB(left, tip - past, right, tip + depth)
        : Rect.fromLTRB(left, tip - depth, right, tip + past);
  }

  /// Draws a lone stem with its flag, or the notes of a beamed group: one
  /// straight beam, stems of varying length reaching it, with the further
  /// beams of its short notes.
  void _drawStems(Canvas canvas, _Stems stems) {
    final _Stems(notes: group, :up, :kneeY) = stems;
    for (final acc in stems.tuplets) {
      _drawTuplet(canvas, acc, kneeY: kneeY);
    }
    final anchors = group.map(_stemAnchor).toList();
    final beamY = _tipOf(stems);
    if (group.length == 1) {
      final n = group.single;
      final anchor = anchors.single;
      canvas.drawLine(anchor, Offset(anchor.dx, beamY), _stemPaint);
      final flag = Smufl.flag(n.beams, up: n.up);
      if (flag != null) {
        Smufl.draw(canvas, flag, anchor.dx, beamY, _s * n.scale, _stemInk);
      }
      return;
    }
    // The beams stack on the first stem's side, so a stem coming from the other
    // side runs on to reach them.
    final towardsHeads = (up ? 1.0 : -1.0) * _s;
    for (final (i, a) in anchors.indexed) {
      final runsOn = kneeY != null && group[i].up != up
          ? beamDepth(group[i].beams) * towardsHeads
          : 0;
      canvas.drawLine(a, Offset(a.dx, beamY + runsOn), _stemPaint);
    }
    final beamPaint = Paint()
      ..color = _stemInk
      ..strokeWidth = Smufl.beamThickness * _s
      ..strokeCap = StrokeCap.butt;
    final spans = beamSpansOf(
      [for (final n in group) n.beams],
      struckWithPrevious: (i) =>
          group[i].note.isChord &&
          group[i].note.positionDivisions ==
              group[i - 1].note.positionDivisions,
    );
    final xs = [for (final a in anchors) a.dx];
    for (final span in spans) {
      final (from, to) = beamEdges(span, xs, _s);
      final y = beamY + span.level * beamStep * towardsHeads;
      canvas.drawLine(Offset(from, y), Offset(to, y), beamPaint);
    }
    final depth = beamDepth(stems.mostBeams);
    _record(
      Rect.fromLTRB(
        anchors.first.dx,
        beamY - _s * (0.6 + (up ? 0 : depth)),
        anchors.last.dx,
        beamY + _s * (0.6 + (up ? depth : 0)),
      ),
      const SymbolDescriptor.beam(),
    );
  }

  void _drawDots(Canvas canvas, double x, double y, int dots) {
    for (var i = 0; i < dots; i++) {
      Smufl.draw(
        canvas,
        Smufl.augmentationDot,
        x + Smufl.noteheadWidth * _s / 2 + _s * (0.3 + i * 0.5),
        y,
        _s,
        _ink,
      );
    }
  }

  void _drawLedgerLines(Canvas canvas, double x, double y, double bottomLineY) {
    final topLineY = bottomLineY - _staffHeight;
    final ext = Smufl.legerLineExtension * _s;
    final half = Smufl.noteheadWidth * _s / 2 + ext;
    final paint = Paint()
      ..color = palette.crafted
          ? palette.barLine
          : palette.staffLine.withValues(alpha: 0.8)
      ..strokeWidth = Smufl.legerLineThickness * _s;
    for (var ly = bottomLineY + _s; ly <= y + 0.5; ly += _s) {
      canvas.drawLine(Offset(x - half, ly), Offset(x + half, ly), paint);
    }
    for (var ly = topLineY - _s; ly >= y - 0.5; ly -= _s) {
      canvas.drawLine(Offset(x - half, ly), Offset(x + half, ly), paint);
    }
  }

  String _headGlyph(NoteEvent note) {
    final div = document.attributes.divisions;
    // A cymbal (the bridged x / xOpen head class, derived once in the shared
    // crate — never re-derived from GM ranges here) takes the x form
    // following the same duration class as ordinary heads: filled x for
    // quarter and shorter, the open x forms for half and whole.
    final headClass = note.unpitched?.headClass;
    if (headClass == HeadClass.x || headClass == HeadClass.xOpen) {
      if (note.noteType == 'whole' ||
          (note.noteType == null && note.durationDivisions >= 4 * div)) {
        return Smufl.noteheadXWhole;
      }
      if (note.noteType == 'half' ||
          (note.noteType == null && note.durationDivisions >= 2 * div)) {
        return Smufl.noteheadXHalf;
      }
      return Smufl.noteheadXBlack;
    }
    switch (note.noteType) {
      case 'whole':
        return Smufl.noteheadWhole;
      case 'half':
        return Smufl.noteheadHalf;
      case null:
        if (note.durationDivisions >= 4 * div) return Smufl.noteheadWhole;
        if (note.durationDivisions >= 2 * div) return Smufl.noteheadHalf;
        return Smufl.noteheadBlack;
      default:
        return Smufl.noteheadBlack;
    }
  }

  int get _divisions => math.max(1, document.attributes.divisions);

  bool _fillsMeasure(NoteEvent rest, NotationMeasure measure) =>
      restFillsMeasure(rest, measure.time, _divisions);

  String _restGlyph(NoteEvent rest, NotationMeasure measure) => restGlyphOf(
    rest.noteType,
    quarters: rest.durationDivisions / _divisions,
    fillsMeasure: _fillsMeasure(rest, measure),
  );

  void _text(
    Canvas canvas,
    String text,
    double x,
    double y, {
    double size = 13,
    required Color color,
    bool italic = false,
  }) {
    if (text.isEmpty) return;
    TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: textFontFamily ?? palette.words.fontFamily,
            color: color,
            fontSize: size,
            fontStyle: italic ? FontStyle.italic : FontStyle.normal,
          ),
        ),
        textDirection: TextDirection.ltr,
      )
      ..layout()
      ..paint(canvas, Offset(x, y));
  }

  double _textWidth(String text, double size, {bool italic = false}) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: textFontFamily ?? palette.words.fontFamily,
          fontSize: size,
          fontStyle: italic ? FontStyle.italic : FontStyle.normal,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    return tp.width;
  }

  @override
  bool shouldRepaint(PartitionPainter old) =>
      old.document != document ||
      old.systems != systems ||
      old.elapsedMs != elapsedMs ||
      old.activeNotes != activeNotes ||
      old.selectedHands != selectedHands ||
      !setEquals(old.mutedDrumPieces, mutedDrumPieces) ||
      old.viewTop != viewTop ||
      old.viewBottom != viewBottom ||
      old.textFontFamily != textFontFamily ||
      old.staffSpace != staffSpace ||
      old.palette != palette ||
      old.practiceRange != practiceRange ||
      !listEquals(old.page, page) ||
      old.nextLabel != nextLabel ||
      old.handles != handles ||
      old.drums != drums;
}

/// A note's drawn geometry (head centre + stem direction), used for beaming.
class _Note {
  final double x;
  final double y;
  final bool up;
  final NoteEvent note;

  /// Glyph scale — 1.0 for ordinary notes, smaller for grace notes.
  final double scale;

  /// Beams or flags it takes.
  int get beams => beamCountOf(note.noteType);

  const _Note(this.x, this.y, this.up, this.note, [this.scale = 1.0]);
}

/// One beamed group of a measure, possibly spanning both staves.
class _BeamGroup {
  /// Every written member, hidden ones included.
  final List<NoteEvent> members;

  /// The members engraved so far.
  final List<_Note> shown = [];

  /// Tuplets of a group that [crossesStaves], drawn with its beam.
  final List<_TupletAcc> tuplets = [];

  _BeamGroup(this.members);

  late final bool crossesStaves = members.any(
    (n) => n.staff != members.first.staff,
  );
}

/// A lone stem, or the stems a beam joins.
class _Stems {
  final List<_Note> notes;
  final bool up;

  /// Height of a beam running between the staves.
  final double? kneeY;

  /// Tuplets whose number goes with the beam.
  final List<_TupletAcc> tuplets;

  /// What the stems gave up to another voice, in staff spaces.
  double shortening = 0;

  int get mostBeams => notes.map((n) => n.beams).reduce(math.max);

  _Stems(this.notes, this.up, {this.kneeY, this.tuplets = const []});
}

/// Tracks open tie/slur starts within a system so the arc can be drawn when the
/// matching stop note is reached. Ties key on pitch (same note resumed); slurs
/// key on staff+voice and nest as a stack.
class _Arcs {
  final Map<String, Offset> _ties = {};
  final Map<String, List<_SlurOpen>> _slurs = {};

  void putTie(String key, Offset start) => _ties[key] = start;
  Offset? takeTie(String key) => _ties.remove(key);

  void pushSlur(String key, Offset start) =>
      _slurs.putIfAbsent(key, () => <_SlurOpen>[]).add(_SlurOpen(start));

  /// Updates the open slur's highest note (smallest y) as the phrase is drawn.
  void observeSlur(String key, double y) {
    final stack = _slurs[key];
    if (stack != null && stack.isNotEmpty && y < stack.last.minY) {
      stack.last.minY = y;
    }
  }

  _SlurOpen? popSlur(String key) {
    final stack = _slurs[key];
    if (stack == null || stack.isEmpty) return null;
    return stack.removeLast();
  }
}

/// An open slur: its start point and the highest note (smallest y) seen so far.
class _SlurOpen {
  final Offset start;
  double minY;
  _SlurOpen(this.start) : minY = start.dy;
}

/// Accumulates a tuplet's notes so its number/bracket can be drawn once the
/// group (`actual` notes) is complete.
class _TupletAcc {
  final int actual;
  final List<double> xs = [];
  final List<double> ys = [];

  /// Which way the first stem goes.
  bool up = true;
  bool allBeamed = true;

  /// Whether a beam running between the staves carries the number.
  bool withBeam = false;

  _TupletAcc(this.actual);

  void add(double x, double y, {required bool up, required bool beamed}) {
    if (ys.isEmpty) this.up = up;
    xs.add(x);
    ys.add(y);
    if (!beamed) allBeamed = false;
  }

  /// A rest is under the number too, and no beam reaches it.
  void addRest(double x) {
    xs.add(x);
    allBeamed = false;
  }
}

/// Assigns text (e.g. expression words) to stacked rows so overlapping items at
/// nearby x-positions don't collide: each item takes the lowest row whose last
/// occupied x has cleared, else a new row above.
class _TextLanes {
  final double rowGap;
  final List<double> _rowEndX = [];
  _TextLanes(this.rowGap);

  /// Baseline Y for an item of [width] starting at [x]; rows stack upward.
  double yFor(double x, double width, double baseY) {
    for (var r = 0; r < _rowEndX.length; r++) {
      if (_rowEndX[r] <= x) {
        _rowEndX[r] = x + width;
        return baseY - r * rowGap;
      }
    }
    _rowEndX.add(x + width);
    return baseY - (_rowEndX.length - 1) * rowGap;
  }
}
