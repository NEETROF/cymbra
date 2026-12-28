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

import '../src/rust/api/musicxml.dart' show TimeSignature;
import 'performance_scoring_core.dart';
import 'player_data.dart';
import 'session_summary.dart';

/// What the end-of-piece screens need of the score, captured from the player
/// when the run finished.
class ReplayScore {
  const ReplayScore({
    required this.notes,
    this.tieContinuations = const [],
    this.rests = const [],
    required this.bpm,
    required this.songEndMs,
    required this.keyFifths,
    this.measureKeyFifths = const [],
    this.measureTimes = const [],
    required this.beats,
    required this.beatType,
    required this.measureStartMs,
    this.writtenMeasureOf = const [],
    this.isPercussion = false,
  });

  /// Builds the context from the current player state (same piece).
  factory ReplayScore.fromPlayer(PlayerData d) => ReplayScore(
    // Judgments index the notes the run asked for: a piece the kit lacks is
    // neither awaited nor judged.
    notes: d.awaitedNotes,
    tieContinuations: d.visibleTieContinuations,
    rests: d.visibleRests,
    bpm: d.bpm,
    songEndMs: d.songEndMs,
    keyFifths: d.keyFifths,
    measureKeyFifths: d.measureKeyFifths,
    measureTimes: d.measureTimes,
    beats: d.beats,
    beatType: d.beatType,
    measureStartMs: d.measureStartMs,
    writtenMeasureOf: d.writtenMeasureOf,
    isPercussion: d.isPercussion,
  );

  /// The notes of the run, in the order the judgments index them.
  final List<TimedNote> notes;

  /// Render-only continuations of tied notes.
  final List<TimedNote> tieContinuations;
  final List<TimedRest> rests;
  final int bpm;
  final double songEndMs;
  final int keyFifths;

  /// Per played measure, like [measureStartMs].
  final List<int> measureKeyFifths;
  final List<TimeSignature> measureTimes;
  final int beats;
  final int beatType;

  /// Start of every measure as played, repeats unrolled.
  final List<int> measureStartMs;

  /// The written measure of each played one; empty when they are the same.
  final List<int> writtenMeasureOf;

  /// Decides which channel sounds the notes, and the words for them.
  final bool isPercussion;

  int get slotCount => measureStartMs.isEmpty ? 1 : measureStartMs.length;

  /// Number of written measures.
  int get measureCount {
    if (writtenMeasureOf.isEmpty) return slotCount;
    var last = 0;
    for (final m in writtenMeasureOf) {
      if (m > last) last = m;
    }
    return last + 1;
  }

  /// The played measure containing [ms].
  int slotOf(num ms) {
    var slot = 0;
    for (var i = 0; i < measureStartMs.length; i++) {
      if (ms >= measureStartMs[i]) slot = i;
    }
    return slot;
  }

  /// The written measure of played measure [slot], from 0.
  int measureOfSlot(int slot) =>
      slot < writtenMeasureOf.length ? writtenMeasureOf[slot] : slot;

  double slotStart(int slot) =>
      slot < measureStartMs.length ? measureStartMs[slot].toDouble() : 0;

  double slotEnd(int slot) => slot + 1 < measureStartMs.length
      ? measureStartMs[slot + 1].toDouble()
      : songEndMs;

  int keyAt(int slot) =>
      slot < measureKeyFifths.length ? measureKeyFifths[slot] : keyFifths;

  int beatsAt(int slot) =>
      slot < measureTimes.length ? measureTimes[slot].beats : beats;

  /// The beat [ms] falls on in played measure [slot], from 1, and whether it is
  /// the half after it. An opening upbeat counts from the end of its measure.
  ({int beat, bool half}) beatAt(num ms, int slot) {
    final count = beatsAt(slot);
    final length = slotEnd(slot) - slotStart(slot);
    if (count <= 0 || length <= 0) return (beat: 1, half: false);
    var beatMs = length / count;
    var before = 0.0;
    if (slot == 0 && slotCount > 1 && beatsAt(1) == count) {
      final full = slotEnd(1) - slotStart(1);
      if (length < full * .9) {
        beatMs = full / count;
        before = count - length / beatMs;
      }
    }
    final position = before + (ms - slotStart(slot)) / beatMs;
    var beat = (position + .12).floor();
    final rest = position - beat;
    beat = beat.clamp(0, count - 1);
    return (beat: beat + 1, half: rest > .38 && rest < .62);
  }
}

/// What went wrong with a note.
enum MistakeKind {
  missed,
  early,
  late,

  /// Another note played instead of it, or one the score does not have.
  wrong,

  /// Played on time but let go too soon. Shown in the review only: it is not a
  /// note to redo.
  shortHold;

  bool get counts => this != shortHold;
}

MistakeKind? _kindOf(NoteJudgment j) {
  if (j.wrong) return MistakeKind.wrong;
  final sustain = j.sustainRatio;
  return switch (j.verdict) {
    TimingVerdict.missed => MistakeKind.missed,
    TimingVerdict.early => MistakeKind.early,
    TimingVerdict.late => MistakeKind.late,
    // A percussion stroke has no sustain at all, so it is never too short.
    _ => sustain != null && sustain < .5 ? MistakeKind.shortHold : null,
  };
}

/// One step of the review: the notes of one chord that went wrong the same way.
class RunMistake {
  const RunMistake({
    required this.kind,
    required this.startMs,
    required this.slot,
    required this.measure,
    required this.waitMode,
    this.expected = const [],
    this.played,
  });

  final MistakeKind kind;

  /// Where it stands in the piece.
  final int startMs;

  /// The played measure, and the written one, from 0.
  final int slot;
  final int measure;
  final bool waitMode;

  /// The written notes concerned; empty for a note played in excess.
  final List<NoteJudgment> expected;

  /// The wrong note, when there is one.
  final NoteJudgment? played;

  /// Number of notes to redo it stands for.
  int get count => !kind.counts ? 0 : (expected.isEmpty ? 1 : expected.length);

  /// Found late while the score was waiting: nothing was missed.
  bool get isSlow => waitMode && kind == MistakeKind.late;

  double get offsetMs => _mean([for (final j in expected) ?j.timingOffsetMs]);
  double get reactionMs => _mean([for (final j in expected) ?j.reactionMs]);
  double get heldRatio => _mean([for (final j in expected) ?j.sustainRatio]);
}

double _mean(List<double> values) =>
    values.isEmpty ? 0 : values.reduce((a, b) => a + b) / values.length;

/// The strokes of one kit piece over the run.
class PieceTiming {
  const PieceTiming({
    required this.pieceId,
    required this.total,
    required this.missed,
    required this.offsets,
  });

  final String pieceId;
  final int total;
  final int missed;

  /// Signed distance of each stroke to its beat, in milliseconds.
  final List<double> offsets;

  double get averageMs => _mean(offsets);

  /// Off the beat on average, by more than a perfect stroke allows.
  bool get isOff => averageMs.abs() > ScoringWindows.freePerfectMs;

  /// Off the beat often enough to speak of a habit: one or two strokes are not.
  bool get isHabit => isOff && offsets.length >= 3;
}

/// Measures to practise, written ones, from 0, both included.
class PracticePassage {
  const PracticePassage(this.first, this.last);

  final int first;
  final int last;

  bool contains(int measure) => measure >= first && measure <= last;

  @override
  bool operator ==(Object other) =>
      other is PracticePassage && other.first == first && other.last == last;

  @override
  int get hashCode => Object.hash(first, last);

  @override
  String toString() => 'PracticePassage($first, $last)';
}

/// The two measures in a row with the most notes to redo, the first ones on a
/// tie, or null when no two of them reach [minimum]. [redo] holds the notes to
/// redo of each written measure. A piece of one measure gives that measure.
PracticePassage? passageToPractise(List<int> redo, {int minimum = 3}) {
  if (redo.length == 1) {
    return redo.single >= minimum ? const PracticePassage(0, 0) : null;
  }
  PracticePassage? best;
  var most = minimum - 1;
  for (var i = 0; i + 1 < redo.length; i++) {
    final count = redo[i] + redo[i + 1];
    if (count > most) {
      most = count;
      best = PracticePassage(i, i + 1);
    }
  }
  return best;
}

/// Everything the end-of-piece screens say about a run, note by note.
class RunReview {
  RunReview._({
    required this.score,
    required this.result,
    required this.mistakes,
    required this.notesByMeasure,
    required this.redoByMeasure,
  }) : passage = passageToPractise(redoByMeasure);

  factory RunReview.of(ReplayScore score, SessionResult result) {
    final mistakes = _mistakesOf(score, result.notes);
    final notes = List.filled(score.measureCount, 0);
    for (final j in result.notes) {
      if (!j.wrong) notes[score.measureOfSlot(score.slotOf(j.startMs))]++;
    }
    final redo = List.filled(score.measureCount, 0);
    for (final m in mistakes) {
      redo[m.measure] += m.count;
    }
    return RunReview._(
      score: score,
      result: result,
      mistakes: mistakes,
      notesByMeasure: notes,
      redoByMeasure: redo,
    );
  }

  final ReplayScore score;
  final SessionResult result;

  /// The steps of the review, in the order of the piece.
  final List<RunMistake> mistakes;

  /// Notes judged, and notes to redo, in each written measure.
  final List<int> notesByMeasure;
  final List<int> redoByMeasure;

  /// What the app proposes to practise.
  final PracticePassage? passage;

  int get noteCount => result.notes.where((j) => !j.wrong).length;
  int get redoCount => redoByMeasure.fold(0, (a, b) => a + b);

  /// The sign over each written note to redo, by its rank in the score.
  late final Map<int, MistakeKind> marks = {
    for (final m in mistakes)
      if (m.kind.counts)
        for (final j in m.expected) j.noteIndex: m.kind,
  };

  /// Every step is a note found late: the run waited for each note.
  bool get allSlow => mistakes.isNotEmpty && mistakes.every((m) => m.isSlow);

  /// Notes to redo in [passage], by kind. A wrong note standing for a written
  /// one counts as `wrong`; one in excess is counted apart.
  ({Map<MistakeKind, int> written, int excess}) redoIn(
    PracticePassage? passage,
  ) {
    final written = <MistakeKind, int>{};
    var excess = 0;
    for (final m in mistakes) {
      if (!m.kind.counts) continue;
      if (passage != null && !passage.contains(m.measure)) continue;
      if (m.expected.isEmpty) {
        excess++;
      } else {
        written[m.kind] = (written[m.kind] ?? 0) + m.count;
      }
    }
    return (written: written, excess: excess);
  }

  int notesIn(PracticePassage passage) {
    var count = 0;
    for (var m = passage.first; m <= passage.last; m++) {
      count += notesByMeasure[m];
    }
    return count;
  }

  /// The measures outside the proposed passage with the most to redo, at most
  /// [limit], hardest first.
  List<int> otherMeasures({int limit = 2}) {
    final others = [
      for (var i = 0; i < redoByMeasure.length; i++)
        if (redoByMeasure[i] > 0 && !(passage?.contains(i) ?? false)) i,
    ];
    others.sort((a, b) {
      final by = redoByMeasure[b].compareTo(redoByMeasure[a]);
      return by != 0 ? by : a.compareTo(b);
    });
    return others.take(limit).toList();
  }

  /// The played measures to draw for [wanted]: its two measures the time they
  /// went worst. Without mistakes, the first measures of the piece.
  List<int> slotsFor(PracticePassage? wanted) {
    final shown = wanted ?? _worstPair();
    var best = 0;
    var most = -1;
    for (var slot = 0; slot < score.slotCount; slot++) {
      if (score.measureOfSlot(slot) != shown.first) continue;
      final count = _redoAtSlot(slot) + _redoAtSlot(slot + 1);
      if (count > most) {
        most = count;
        best = slot;
      }
    }
    return [
      best,
      if (shown.last > shown.first && best + 1 < score.slotCount) best + 1,
    ];
  }

  PracticePassage _worstPair() =>
      passage ??
      passageToPractise(redoByMeasure, minimum: 1) ??
      PracticePassage(0, score.measureCount > 1 ? 1 : 0);

  int _redoAtSlot(int slot) =>
      mistakes.where((m) => m.slot == slot).fold(0, (sum, m) => sum + m.count);

  /// First and last written measure played with ([wait]) or without Wait Mode.
  PracticePassage? measuresPlayed({required bool wait}) {
    int? first, last;
    for (final j in result.notes) {
      if (j.wrong || j.waitMode != wait) continue;
      final m = score.measureOfSlot(score.slotOf(j.startMs));
      if (first == null || m < first) first = m;
      if (last == null || m > last) last = m;
    }
    return first == null ? null : PracticePassage(first, last!);
  }

  /// The strokes of each kit piece played without Wait Mode, where a distance
  /// to the beat exists. [pieceIdOf] names the piece of a written note.
  List<PieceTiming> timingByPiece(String Function(int gm) pieceIdOf) {
    final byPiece = <String, List<NoteJudgment>>{};
    for (final j in result.notes) {
      if (j.wrong || j.waitMode) continue;
      byPiece.putIfAbsent(pieceIdOf(j.pitch), () => []).add(j);
    }
    return [
      for (final MapEntry(key: id, value: notes) in byPiece.entries)
        PieceTiming(
          pieceId: id,
          total: notes.length,
          missed: notes.where((j) => !j.isHit).length,
          offsets: [
            for (final j in notes)
              if (j.isHit) ?j.timingOffsetMs,
          ],
        ),
    ];
  }
}

/// The written note a [wrong] one was played for: the nearest in time, then in
/// pitch. While the score waits, that is any note of the chord it waits for;
/// else a missed one that no other wrong note stands for ([playedFor]).
NoteJudgment? _meantBy(
  NoteJudgment wrong,
  List<NoteJudgment> written,
  Map<NoteJudgment, NoteJudgment> playedFor,
) {
  int gapTo(NoteJudgment j) => (j.startMs - wrong.startMs).abs();
  bool near(NoteJudgment j) {
    if (j.waitMode != wrong.waitMode) return false;
    if (wrong.waitMode) return gapTo(j) <= 1;
    return gapTo(j) <= ScoringWindows.freeBindMs &&
        j.verdict == TimingVerdict.missed &&
        !playedFor.containsKey(j);
  }

  NoteJudgment? nearest;
  for (final j in written.where(near)) {
    if (nearest == null) {
      nearest = j;
      continue;
    }
    final sooner = gapTo(j).compareTo(gapTo(nearest));
    final closer = (j.pitch - wrong.pitch).abs().compareTo(
      (nearest.pitch - wrong.pitch).abs(),
    );
    if (sooner < 0 || (sooner == 0 && closer < 0)) nearest = j;
  }
  return nearest;
}

List<RunMistake> _mistakesOf(ReplayScore score, List<NoteJudgment> judgments) {
  final written = [
    for (final j in judgments)
      if (!j.wrong) j,
  ];
  // A wrong note goes with the written one it was played for: one mistake, not
  // two.
  final playedFor = <NoteJudgment, NoteJudgment>{};
  final steps = <RunMistake>[];
  for (final wrong in judgments.where((j) => j.wrong)) {
    // On a kit, two strokes at once are two hands: nothing says which one an
    // extra stroke stood for.
    final meant = score.isPercussion
        ? null
        : _meantBy(wrong, written, playedFor);
    if (meant != null) {
      playedFor.putIfAbsent(meant, () => wrong);
      continue;
    }
    final slot = score.slotOf(wrong.startMs);
    steps.add(
      RunMistake(
        kind: MistakeKind.wrong,
        startMs: wrong.startMs,
        slot: slot,
        measure: score.measureOfSlot(slot),
        waitMode: wrong.waitMode,
        played: wrong,
      ),
    );
  }

  final groups = <(int, int, MistakeKind, bool, int), List<NoteJudgment>>{};
  for (final j in written) {
    final played = playedFor[j];
    final kind = played != null ? MistakeKind.wrong : _kindOf(j);
    if (kind == null) continue;
    final staff = j.noteIndex >= 0 && j.noteIndex < score.notes.length
        ? score.notes[j.noteIndex].staff
        : 1;
    // Each kit piece is named on its own, and so is each wrong note.
    final apart = score.isPercussion || played != null ? j.noteIndex : -1;
    groups
        .putIfAbsent((j.startMs, staff, kind, j.waitMode, apart), () => [])
        .add(j);
  }
  for (final MapEntry(key: (start, _, kind, wait, _), value: notes)
      in groups.entries) {
    final slot = score.slotOf(start);
    steps.add(
      RunMistake(
        kind: kind,
        startMs: start,
        slot: slot,
        measure: score.measureOfSlot(slot),
        waitMode: wait,
        expected: notes,
        played: playedFor[notes.first],
      ),
    );
  }
  // The sort is not stable: the rank keeps the order of the score at one time.
  final ranked = [for (var i = 0; i < steps.length; i++) (steps[i], i)]
    ..sort((a, b) {
      final by = a.$1.startMs.compareTo(b.$1.startMs);
      return by != 0 ? by : a.$2.compareTo(b.$2);
    });
  return [for (final (step, _) in ranked) step];
}

/// The notes as the player played them: each where it was struck, for as long
/// as it was held. A missed note is silent.
List<TimedNote> playedNotesOf(ReplayScore score, SessionResult result) {
  final notes = <TimedNote>[];
  for (final j in result.notes) {
    if (j.wrong) {
      notes.add(TimedNote(pitch: j.pitch, startMs: j.startMs, durationMs: 200));
      continue;
    }
    if (j.verdict == TimingVerdict.missed) continue;
    final start = j.waitMode
        ? j.startMs
        : j.startMs + (j.timingOffsetMs ?? 0).round();
    final written = j.noteIndex >= 0 && j.noteIndex < score.notes.length
        ? score.notes[j.noteIndex].durationMs
        : 300;
    // A stroke has no sustain: it rings for its written length.
    final held = (written * (j.sustainRatio ?? 1)).round();
    notes.add(
      TimedNote(
        pitch: j.pitch,
        startMs: start < 0 ? 0 : start,
        durationMs: held < 80 ? 80 : held,
      ),
    );
  }
  notes.sort((a, b) => a.startMs.compareTo(b.startMs));
  return notes;
}
