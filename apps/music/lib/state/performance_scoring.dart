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

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:uuid/uuid.dart';

import '../services/clock_service.dart';
import 'drum_kit.dart';
import 'grace_notes.dart';
import 'performance_scoring_core.dart';
import 'player_data.dart';
import 'session_summary.dart';

part 'performance_scoring.g.dart';

/// A transient per-note hit effect for the Guitar-Hero–style feedback layer.
/// Carries just enough for the effects painter to place and fade a spark; the UI
/// discards it after a short time (nothing here persists).
class HitEffect {
  final int pitch;
  final TimingVerdict verdict;
  final bool wrong;

  /// Wall-clock ms the effect was created (for fade timing in the UI).
  final int atMs;

  const HitEffect({
    required this.pitch,
    required this.verdict,
    required this.wrong,
    required this.atMs,
  });
}

/// Immutable live scoring state watched by the gauge and effects widgets.
class ScoringData {
  /// Whether a scored run is active (drives gauge/effects visibility).
  final bool active;

  /// Live synchronization percentage in [0, 100] (100 before any judgment).
  final double syncPercent;

  final int combo;
  final int bestCombo;

  /// Most-recent hit effects (bounded, transient).
  final List<HitEffect> recentHits;

  /// The finished run's result, set at song end (drives the summary modal).
  final SessionResult? lastResult;

  const ScoringData({
    this.active = false,
    this.syncPercent = 100,
    this.combo = 0,
    this.bestCombo = 0,
    this.recentHits = const [],
    this.lastResult,
  });

  /// Feedback tier 0–4 derived purely from [syncPercent].
  int get tier => feedbackTier(syncPercent);

  ScoringData copyWith({
    bool? active,
    double? syncPercent,
    int? combo,
    int? bestCombo,
    List<HitEffect>? recentHits,
    SessionResult? lastResult,
    bool clearLastResult = false,
  }) => ScoringData(
    active: active ?? this.active,
    syncPercent: syncPercent ?? this.syncPercent,
    combo: combo ?? this.combo,
    bestCombo: bestCombo ?? this.bestCombo,
    recentHits: recentHits ?? this.recentHits,
    lastResult: clearLastResult ? null : (lastResult ?? this.lastResult),
  );
}

/// Mutable per-note tracking used by the matcher (kept off the immutable state).
class _Tracked {
  final int index;
  final TimedNote note;
  TimingVerdict? verdict;
  bool waitMode = false;
  double? timingOffsetMs;
  double? reactionMs;
  int? gateOpenWallMs;
  double sustainRatio = 0;
  bool sustainFinal = false;
  bool resolved = false; // hit or missed

  /// The first press of its ornament, when it was not the written note: that is
  /// when the player started it.
  ({double at, int wallMs})? started;

  /// When the last key of its ornament went up, while none is held.
  double? releasedAt;

  _Tracked(this.index, this.note);

  bool get isHit =>
      resolved && verdict != null && verdict != TimingVerdict.missed;
}

const int _maxRecentHits = 8;

/// Evaluates a live performance against the scored notes and exposes the rolling
/// synchronization score, combo, and per-note judgments. Driven by the [Player]
/// via [startRun]/[noteOn]/[noteOff]/[tick]/[finishRun]; it never drives
/// playback. See design D1/D2/D10.
@riverpod
class PerformanceScorer extends _$PerformanceScorer {
  final List<_Tracked> _tracked = [];

  /// The small notes of the run: played or left out, they are not judged.
  List<GraceNote> _graces = const [];
  final Map<int, int> _heldBound = {}; // pitch -> tracked index
  final List<NoteJudgment> _wrong = [];

  /// The keys down now, with where each was pressed and in which mode.
  final Map<int, ({double at, bool waitMode})> _held = {};

  // Captured run metadata.
  String _pieceId = '';
  String _title = '';
  String _hands = 'both';
  double _speed = 1;

  /// Whether the run being judged is a **percussion** one (change:
  /// add-drum-scoring): attacks then bind at the kit piece's grain rather than
  /// by pitch equality, the hi-hat articulation shades the verdict, and the
  /// sustain dimension does not exist.
  bool _percussion = false;

  /// Whether the run's input is acoustic detection (change:
  /// add-acoustic-piano-input): releases are then unobservable (the damper
  /// pedal masks them), so the sustain dimension is excluded exactly as on a
  /// percussion run.
  bool _acoustic = false;

  /// The regimes with no sustain dimension — one guard for every sustain site.
  bool get _sustainless => _percussion || _acoustic;

  int _combo = 0;
  int _bestCombo = 0;
  final List<HitEffect> _recent = [];

  @override
  ScoringData build() => const ScoringData();

  Clock get _clock => ref.read(clockProvider);

  /// Begins a scored run over [notes] (the visible scored notes at start).
  ///
  /// [percussion] switches the judgment to the drum model (change:
  /// add-drum-scoring) — one flag, read by every branch below, so the two
  /// instruments cannot end up with two independent matchers.
  void startRun({
    required String pieceId,
    required String title,
    required String hands,
    required double speed,
    required List<TimedNote> notes,
    bool percussion = false,
    bool acousticInput = false,
  }) {
    _tracked
      ..clear()
      ..addAll([
        for (final (i, note) in notes.indexed)
          if (!note.isGrace) _Tracked(i, note),
      ]);
    _graces = splitGraceNotes(notes).graces;
    _heldBound.clear();
    _held.clear();
    _wrong.clear();
    _combo = 0;
    _bestCombo = 0;
    _recent.clear();
    _pieceId = pieceId;
    _title = title;
    _hands = hands;
    _speed = speed;
    _percussion = percussion;
    _acoustic = acousticInput;
    state = const ScoringData(active: true, syncPercent: 100);
  }

  /// Discards the current run without producing a result (e.g. the render mode
  /// left the scored views mid-run).
  void cancelRun() {
    if (!state.active) return;
    _tracked.clear();
    _heldBound.clear();
    _wrong.clear();
    state = state.copyWith(active: false);
  }

  /// The speed changed under way: the run counts at its slowest, so that a piece
  /// slowed down for its hard measures is not mastered.
  void slowedTo(double speed) {
    if (state.active) _speed = math.min(_speed, speed);
  }

  /// Records a key press at [clocks] under [waitMode]. Binds to the best
  /// matching pending onset — judged on the mode's clock (see [judgmentClock])
  /// — or records an extra/wrong note.
  void noteOn(int pitch, ScoreClocks clocks, {required bool waitMode}) {
    if (!state.active) return;
    final playheadMs = judgmentClock(clocks, waitMode: waitMode);
    _held[pitch] = (at: playheadMs, waitMode: waitMode);
    final ornamented = _ornamentedBy(pitch, playheadMs, waitMode: waitMode);
    final match = _matchOnset(
      pitch,
      playheadMs,
      waitMode: waitMode,
      ornamented: ornamented,
    );
    if (ornamented != null) {
      ornamented.releasedAt = null;
      if (match == null) {
        if (!ornamented.resolved) {
          ornamented.started ??= (at: playheadMs, wallMs: _clock.nowMs());
        }
        return;
      }
    }
    if (_playsGrace(pitch, playheadMs, match, waitMode: waitMode)) return;
    if (match == null) {
      // In Wait Mode a press only counts as wrong when a gate is actually open
      // (the frozen playhead sits on an onset); presses made while exploring
      // ahead of the gate are ignored, not penalized.
      if (waitMode && !_gateActiveAt(playheadMs)) return;
      _wrong.add(
        NoteJudgment(
          noteIndex: -1,
          pitch: pitch,
          startMs: playheadMs.round(),
          waitMode: waitMode,
          verdict: TimingVerdict.missed,
          sustainRatio: _sustainless ? null : 0,
          wrong: true,
        ),
      );
      _combo = 0;
      _pushEffect(pitch, TimingVerdict.missed, wrong: true);
      _recompute();
      return;
    }

    _bind(match, pitch, playheadMs, waitMode: waitMode);
  }

  /// Judges [t], struck by [pitch] at [playheadMs], or before that by the other
  /// note of its ornament.
  void _bind(
    _Tracked t,
    int pitch,
    double playheadMs, {
    required bool waitMode,
  }) {
    final started = t.started;
    t.waitMode = waitMode;
    if (waitMode) {
      final struck = started?.wallMs ?? _clock.nowMs();
      final reaction = (struck - (t.gateOpenWallMs ?? struck)).toDouble();
      t.reactionMs = reaction;
      t.verdict = verdictForReactionMs(reaction, acousticInput: _acoustic);
    } else {
      final offset = (started?.at ?? playheadMs) - t.note.startMs;
      t.timingOffsetMs = offset;
      t.verdict = verdictForOffsetMs(offset);
    }
    // Open versus closed hi-hat: the stroke bound (and released the gate) on
    // the piece, but the wrong articulation never earns `perfect` — the run
    // completes on hardware with no hi-hat controller, and the difference
    // still costs something (change: add-drum-scoring).
    if (_percussion && !sameStrokeArticulation(t.note.pitch, pitch)) {
      t.verdict = capBelowPerfect(t.verdict!);
    }
    t.resolved = true;
    _heldBound[pitch] = t.index;
    _combo++;
    if (_combo > _bestCombo) _bestCombo = _combo;
    _pushEffect(pitch, t.verdict!, wrong: false);
    _recompute();
  }

  /// Finalizes the sustain of the bound note for [pitch] released at [clocks]
  /// — measured on the clock that *bound* the note (see [sustainClock]), so a
  /// hold that straddles a Wait Mode toggle is not cut short (or stretched) by
  /// the output offset.
  void noteOff(int pitch, ScoreClocks clocks) {
    if (!state.active) return;
    final press = _held.remove(pitch);
    if (press != null) {
      _releaseOrnaments(pitch, clocks);
      _bindCarried(pitch, press, clocks.heard);
    }
    final idx = _heldBound.remove(pitch);
    if (idx == null) return;
    // A percussion release is bookkeeping, never meaning: a stroke's note-off
    // is a property of the module's firmware, so nothing is derived from it —
    // no ratio, no penalty, ever (change: add-drum-scoring). An acoustic
    // release is best-effort at most (the damper pedal): same rule.
    if (_sustainless) return;
    final t = _tracked[idx];
    if (t.sustainFinal || t.note.ornament != null) return;
    final releasedAt = sustainClock(clocks, boundInWaitMode: t.waitMode);
    final held = (releasedAt - t.note.startMs).clamp(0.0, double.infinity);
    t.sustainRatio = sustainRatioFor(held, t.note.durationMs.toDouble());
    t.sustainFinal = true;
    _recompute();
  }

  /// Advances time-based bookkeeping to [clocks] under [waitMode]: stamps the
  /// gate-open time for onsets the frozen playhead has reached (Wait Mode), marks
  /// unplayed onsets missed once their bind window has passed (free run only), and
  /// auto-finalizes sustain for notes held past their end — each on the clock
  /// that bound it (see [sustainClock]).
  void tick(ScoreClocks clocks, {required bool waitMode}) {
    if (!state.active) return;
    final playheadMs = judgmentClock(clocks, waitMode: waitMode);
    var changed = false;
    for (final t in _tracked) {
      if (waitMode &&
          !t.resolved &&
          t.gateOpenWallMs == null &&
          (t.note.startMs - playheadMs).abs() <= 1) {
        t.gateOpenWallMs = _clock.nowMs();
      }
      if (!waitMode && !t.resolved && _missDeadline(t) < playheadMs) {
        // Held since the end of an ornament.
        final press = _held[t.note.pitch];
        if (press != null && _bindCarried(t.note.pitch, press, playheadMs)) {
          continue;
        }
        t.verdict = TimingVerdict.missed;
        t.waitMode = false;
        t.resolved = true;
        _combo = 0;
        _pushEffect(t.note.pitch, TimingVerdict.missed, wrong: false);
        changed = true;
      }
      if (t.note.ornament != null) {
        changed = _sustainOrnament(t, clocks) || changed;
      } else if (!_sustainless &&
          t.isHit &&
          !t.sustainFinal &&
          !_heldBound.containsValue(t.index)) {
        final noteClock = sustainClock(clocks, boundInWaitMode: t.waitMode);
        if (noteClock >= t.note.startMs + t.note.durationMs) {
          t.sustainRatio = sustainRatioFor(
            (noteClock - t.note.startMs),
            t.note.durationMs.toDouble(),
          );
          t.sustainFinal = true;
          changed = true;
        }
      }
    }
    if (changed) _recompute();
  }

  /// Ends the run at [clocks], producing and storing the [SessionResult].
  void finishRun(ScoreClocks clocks, {required bool waitMode}) {
    if (!state.active) return;
    // Resolve stragglers: unplayed onsets miss; still-held notes get their
    // sustain from how far the clock that bound them reached.
    for (final t in _tracked) {
      if (!t.resolved) {
        t.verdict = TimingVerdict.missed;
        t.waitMode = waitMode;
        t.resolved = true;
      }
      if (!_sustainless && t.isHit && !t.sustainFinal) {
        final noteClock = sustainClock(clocks, boundInWaitMode: t.waitMode);
        t.sustainRatio = sustainRatioFor(
          ((t.releasedAt ?? noteClock) - t.note.startMs).clamp(
            0.0,
            double.infinity,
          ),
          t.note.durationMs.toDouble(),
        );
        t.sustainFinal = true;
      }
    }

    final result = SessionResult.fromJudgments(
      pieceId: _pieceId,
      title: _title,
      hands: _hands,
      judgments: _buildJudgments(),
      bestCombo: _bestCombo,
      playedAtMs: _clock.nowMs(),
      speed: _speed,
      percussion: _percussion,
      acousticInput: _acoustic,
      runId: const Uuid().v7(),
    );
    state = state.copyWith(
      active: false,
      syncPercent: result.overallSyncPct,
      combo: _combo,
      bestCombo: _bestCombo,
      lastResult: result,
    );
  }

  /// Clears the last result (e.g. after the summary modal is dismissed).
  void clearLastResult() => state = state.copyWith(clearLastResult: true);

  // --- internals --------------------------------------------------------

  /// Whether any pending onset sits at the (frozen) playhead — i.e. a Wait-Mode
  /// gate is open.
  bool _gateActiveAt(double playheadMs) => _tracked.any(
    (t) => !t.resolved && (t.note.startMs - playheadMs).abs() <= 1,
  );

  /// Whether an attack of [pitch] is an attack **of** the written [note] — the
  /// single question that separates a bind from an extra/wrong note.
  ///
  /// Pitch equality for a keyboard score; for a percussion one the shared
  /// stroke identity of `drum_kit.dart` (change: add-drum-scoring), so the
  /// scorer, the Wait Mode gate and the pad feedback all read one table. Note
  /// it deliberately does NOT consult the hi-hat articulation: that shades the
  /// verdict once bound, and never decides binding.
  bool _satisfies(TimedNote note, int pitch) =>
      _percussion ? samePiece(note.pitch, pitch) : note.pitch == pitch;

  /// The note whose ornament [pitch] belongs to at [playheadMs].
  _Tracked? _ornamentedBy(
    int pitch,
    double playheadMs, {
    required bool waitMode,
  }) {
    if (_percussion) return null;
    for (final t in _tracked) {
      if (t.note.ornamentTakes(
        pitch,
        playheadMs,
        early: waitMode ? 1 : ScoringWindows.freeBindMs,
      )) {
        return t;
      }
    }
    return null;
  }

  /// Whether an attack of [pitch] plays a small note rather than [match]: a
  /// later note of the same key is not taken by it.
  bool _playsGrace(
    int pitch,
    double playheadMs,
    _Tracked? match, {
    required bool waitMode,
  }) => _graces.any(
    (g) =>
        g.isPlayableAt(playheadMs) &&
        _satisfies(g.note, pitch) &&
        (match == null ||
            (!waitMode &&
                match.note.startMs > g.decoratedMs &&
                (g.note.startMs - playheadMs).abs() <
                    (match.note.startMs - playheadMs).abs())),
  );

  /// A note its ornament has started can still be played until it ends.
  double _missDeadline(_Tracked t) => t.started == null
      ? t.note.startMs + ScoringWindows.freeBindMs
      : math.max(
          t.note.startMs + ScoringWindows.freeBindMs,
          (t.note.startMs + t.note.durationMs).toDouble(),
        );

  /// Binds [pitch], down since a [press] made for an ornament and until [nowMs],
  /// to the note of the same key that came just after: whoever ends an
  /// ornament on the next note does not strike it twice. Free run only; Wait
  /// Mode takes a key already down by itself.
  bool _bindCarried(
    int pitch,
    ({double at, bool waitMode}) press,
    double nowMs,
  ) {
    final pressedAt = press.at;
    if (press.waitMode ||
        _heldBound.containsKey(pitch) ||
        _ornamentedBy(pitch, pressedAt, waitMode: false) == null) {
      return false;
    }
    for (final t in _tracked) {
      if (!t.resolved &&
          t.note.pitch == pitch &&
          t.note.startMs > pressedAt &&
          t.note.startMs <= nowMs &&
          bindsToOnset(pressedAt - t.note.startMs)) {
        _bind(t, pitch, pressedAt, waitMode: false);
        return true;
      }
    }
    return false;
  }

  bool _ornamentHeld(_Tracked t) => _held.keys.any(t.note.ornament!.holds);

  void _releaseOrnaments(int pitch, ScoreClocks clocks) {
    for (final t in _tracked) {
      if (t.isHit &&
          !t.sustainFinal &&
          (t.note.ornament?.holds(pitch) ?? false) &&
          !_ornamentHeld(t)) {
        t.releasedAt = sustainClock(clocks, boundInWaitMode: t.waitMode);
      }
    }
  }

  /// Between two notes of an ornament the keys may all be up this long (score
  /// ms) without the note being let go.
  static const double _ornamentGapMs = 250;

  /// Closes the sustain of an ornamented note, held as long as any note of its
  /// ornament is. Returns whether it did.
  bool _sustainOrnament(_Tracked t, ScoreClocks clocks) {
    if (_sustainless || !t.isHit || t.sustainFinal) return false;
    final now = sustainClock(clocks, boundInWaitMode: t.waitMode);
    final released = t.releasedAt;
    final ended = now >= t.note.startMs + t.note.durationMs;
    if (!ended && (released == null || now - released <= _ornamentGapMs)) {
      return false;
    }
    t.sustainRatio = sustainRatioFor(
      ((released ?? now) - t.note.startMs).clamp(0.0, double.infinity),
      t.note.durationMs.toDouble(),
    );
    t.sustainFinal = true;
    return true;
  }

  /// The pending onset an attack of [pitch] plays. A press of an ornament never
  /// plays what comes after [ornamented], its note.
  _Tracked? _matchOnset(
    int pitch,
    double playheadMs, {
    required bool waitMode,
    _Tracked? ornamented,
  }) {
    _Tracked? best;
    var bestDelta = double.infinity;
    for (final t in _tracked) {
      if (t.resolved || !_satisfies(t.note, pitch)) continue;
      if (ornamented != null) {
        if (identical(t, ornamented) && t.started != null) return t;
        final TimedNote(:startMs, :durationMs) = ornamented.note;
        if (t.note.startMs >= startMs + durationMs) continue;
      }
      final delta = (t.note.startMs - playheadMs).abs();
      if (waitMode) {
        // The active gate sits exactly at the frozen playhead.
        if (delta <= 1 && delta < bestDelta) {
          best = t;
          bestDelta = delta;
        }
      } else {
        if (delta <= ScoringWindows.freeBindMs && delta < bestDelta) {
          best = t;
          bestDelta = delta;
        }
      }
    }
    return best;
  }

  List<NoteJudgment> _buildJudgments() {
    final list = <NoteJudgment>[
      for (final t in _tracked)
        if (t.resolved)
          NoteJudgment(
            noteIndex: t.index,
            pitch: t.note.pitch,
            startMs: t.note.startMs,
            waitMode: t.waitMode,
            verdict: t.verdict!,
            timingOffsetMs: t.timingOffsetMs,
            reactionMs: t.reactionMs,
            // Absent, not zero, on a percussion stroke — the record carries no
            // sustain at all for a run that has no sustain dimension.
            sustainRatio: _sustainRatioOf(t),
          ),
      ..._wrong,
    ]..sort((a, b) => a.startMs.compareTo(b.startMs));
    return list;
  }

  /// The sustain a judgment records: **absent** on a percussion stroke — the
  /// run has no sustain dimension at all, and 0 would read as "held nothing" —
  /// and 0 on a keyboard note that was never hit.
  double? _sustainRatioOf(_Tracked t) {
    if (_sustainless) return null;
    return t.isHit ? t.sustainRatio : 0;
  }

  /// Recomputes the live synchronization percentage from resolved onsets, using
  /// each hit's provisional-or-final sustain (unfinalized ⇒ full credit so the
  /// gauge doesn't dip while a note is still being held correctly).
  void _recompute() {
    final resolved = _tracked.where((t) => t.resolved);
    final verdicts = resolved.map((t) => t.verdict!);
    final sustains = resolved
        .where((t) => t.isHit)
        .map((t) => t.sustainFinal ? t.sustainRatio : 1.0);
    // Percussion blends two dimensions, renormalized (change:
    // add-drum-scoring); the keyboard blend below is untouched.
    final pct = _percussion
        ? percussionSyncPercent(
            onsetVerdicts: verdicts,
            wrongNotes: _wrong.length,
          )
        : syncPercent(
            onsetVerdicts: verdicts,
            sustainRatios: sustains,
            wrongNotes: _wrong.length,
          );
    state = state.copyWith(
      syncPercent: pct,
      combo: _combo,
      bestCombo: _bestCombo,
      recentHits: List.unmodifiable(_recent),
    );
  }

  void _pushEffect(int pitch, TimingVerdict verdict, {required bool wrong}) {
    _recent.add(
      HitEffect(
        pitch: pitch,
        verdict: verdict,
        wrong: wrong,
        atMs: _clock.nowMs(),
      ),
    );
    if (_recent.length > _maxRecentHits) {
      _recent.removeRange(0, _recent.length - _maxRecentHits);
    }
  }
}
