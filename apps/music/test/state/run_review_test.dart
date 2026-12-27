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

import 'package:flutter_test/flutter_test.dart';
import 'package:music/state/drum_kit.dart';
import 'package:music/state/performance_scoring_core.dart';
import 'package:music/state/player_data.dart';
import 'package:music/state/run_review.dart';
import 'package:music/state/session_summary.dart';

/// Four quarter notes per measure of 2000 ms, the left hand on the first beat.
ReplayScore _score({
  int measures = 4,
  List<int> writtenMeasureOf = const [],
  bool percussion = false,
}) => ReplayScore(
  notes: [
    for (var i = 0; i < measures * 4; i++)
      TimedNote(
        pitch: percussion ? (i.isEven ? 36 : 38) : 60 + i % 4,
        startMs: i * 500,
        durationMs: 500,
        staff: !percussion && i % 4 == 0 ? 2 : 1,
      ),
  ],
  bpm: 120,
  songEndMs: measures * 2000,
  keyFifths: 0,
  beats: 4,
  beatType: 4,
  measureStartMs: [for (var m = 0; m < measures; m++) m * 2000],
  writtenMeasureOf: writtenMeasureOf,
  isPercussion: percussion,
);

NoteJudgment _wrong(int pitch, int ms, {bool wait = false}) => NoteJudgment(
  noteIndex: -1,
  pitch: pitch,
  startMs: ms,
  waitMode: wait,
  verdict: TimingVerdict.missed,
  wrong: true,
);

/// A run of [score] where every note is perfect but those of [verdicts].
RunReview _run(
  ReplayScore score, {
  Map<int, TimingVerdict> verdicts = const {},
  List<NoteJudgment> wrong = const [],
  Map<int, double> sustain = const {},
  bool wait = false,
}) => RunReview.of(
  score,
  SessionResult.fromJudgments(
    pieceId: 'p',
    title: 'Piece',
    hands: 'both',
    judgments: [
      for (var i = 0; i < score.notes.length; i++)
        NoteJudgment(
          noteIndex: i,
          pitch: score.notes[i].pitch,
          startMs: score.notes[i].startMs,
          waitMode: wait,
          verdict: verdicts[i] ?? TimingVerdict.perfect,
          timingOffsetMs: wait
              ? null
              : switch (verdicts[i]) {
                  TimingVerdict.early => -110,
                  TimingVerdict.late => 118,
                  _ => 0,
                },
          reactionMs: wait
              ? (verdicts[i] == TimingVerdict.late ? 810 : 90)
              : null,
          sustainRatio: score.isPercussion ? null : sustain[i] ?? 1,
        ),
      ...wrong,
    ],
    bestCombo: 0,
    playedAtMs: 0,
    speed: 1,
    percussion: score.isPercussion,
  ),
);

void main() {
  const missed = TimingVerdict.missed;
  const late = TimingVerdict.late;
  const early = TimingVerdict.early;

  group('passage to practise', () {
    test('is the two measures in a row with the most notes to redo', () {
      final redo = List.filled(32, 0)
        ..[11] = 5
        ..[12] = 5
        ..[20] = 4
        ..[27] = 2;
      expect(passageToPractise(redo), const PracticePassage(11, 12));
    });

    test('is the earlier pair on a tie', () {
      expect(
        passageToPractise([0, 2, 2, 0, 0, 4, 0]),
        const PracticePassage(1, 2),
      );
      expect(passageToPractise([0, 0, 3, 0]), const PracticePassage(1, 2));
    });

    test('needs three notes to redo', () {
      expect(passageToPractise([1, 1, 0, 2]), isNull);
      expect(passageToPractise([2, 1]), const PracticePassage(0, 1));
      expect(passageToPractise([]), isNull);
    });

    test('is the only measure of a one-measure piece', () {
      final score = _score(measures: 1);
      expect(
        _run(score, verdicts: {0: missed, 1: late, 2: early}).passage,
        const PracticePassage(0, 0),
      );
      expect(_run(score, verdicts: {0: missed, 1: late}).passage, isNull);
    });

    test('adds up both passes of a repeat on the written measure', () {
      // Measures 1 and 2 repeated, then 3: one note to redo each time.
      final score = _score(measures: 5, writtenMeasureOf: [0, 1, 0, 1, 2]);
      final run = _run(score, verdicts: {1: missed, 5: missed, 13: missed});
      expect(run.redoByMeasure, [1, 2, 0]);
      expect(run.notesByMeasure, [8, 8, 4]);
      expect(run.passage, const PracticePassage(0, 1));
    });

    test('counts notes played in excess', () {
      final run = _run(
        _score(),
        wrong: [_wrong(70, 4250), _wrong(71, 4750), _wrong(72, 6250)],
      );
      expect(run.redoByMeasure, [0, 0, 2, 1]);
      expect(run.passage, const PracticePassage(2, 3));
      expect(run.redoIn(run.passage).excess, 3);
    });

    test('counts a wrong note and the note it stood for once', () {
      final run = _run(
        _score(),
        verdicts: {1: missed},
        wrong: [_wrong(64, 520)],
      );
      expect(run.redoByMeasure, [1, 0, 0, 0]);
      expect(run.mistakes.single.kind, MistakeKind.wrong);
      expect(run.mistakes.single.played!.pitch, 64);
      expect(run.mistakes.single.expected.single.noteIndex, 1);
    });

    test('knows only the notes of the hand played', () {
      final both = _score();
      final right = ReplayScore(
        notes: [
          for (final n in both.notes)
            if (n.staff == 1) n,
        ],
        bpm: 120,
        songEndMs: both.songEndMs,
        keyFifths: 0,
        beats: 4,
        beatType: 4,
        measureStartMs: both.measureStartMs,
      );
      final run = _run(right, verdicts: {3: missed, 5: late, 7: missed});
      expect(run.notesByMeasure, [3, 3, 3, 3]);
      expect(run.passage, const PracticePassage(1, 2));
      expect(run.notesIn(run.passage!), 6);
    });

    test('knows only the kit parts played', () {
      final kit = _score(percussion: true);
      final kick = ReplayScore(
        notes: [
          for (final n in kit.notes)
            if (n.pitch == 36) n,
        ],
        bpm: 120,
        songEndMs: kit.songEndMs,
        keyFifths: 0,
        beats: 4,
        beatType: 4,
        measureStartMs: kit.measureStartMs,
        isPercussion: true,
      );
      final run = _run(kick, verdicts: {4: missed, 5: missed, 6: late});
      expect(run.redoByMeasure, [0, 0, 2, 1]);
      expect(run.passage, const PracticePassage(2, 3));
    });
  });

  group('review', () {
    test('a chord with two missed notes is one step', () {
      const score = ReplayScore(
        notes: [
          TimedNote(pitch: 60, startMs: 0, durationMs: 500),
          TimedNote(pitch: 64, startMs: 0, durationMs: 500, isChord: true),
          TimedNote(pitch: 40, startMs: 0, durationMs: 500, staff: 2),
        ],
        bpm: 120,
        songEndMs: 2000,
        keyFifths: 0,
        beats: 4,
        beatType: 4,
        measureStartMs: [0],
      );
      final run = _run(score, verdicts: {0: missed, 1: missed, 2: missed});
      expect(run.mistakes, hasLength(2));
      expect(run.mistakes.first.expected, hasLength(2));
      expect(run.redoCount, 3);
    });

    test('follows the piece, and shows a short hold without counting it', () {
      final run = _run(
        _score(),
        verdicts: {9: late, 2: early},
        sustain: {5: .42},
      );
      expect(
        [for (final m in run.mistakes) m.kind],
        [MistakeKind.early, MistakeKind.shortHold, MistakeKind.late],
      );
      expect(run.redoCount, 2);
      expect(run.mistakes.last.offsetMs, 118);
      expect(run.mistakes[1].heldRatio, .42);
      expect(run.allSlow, isFalse);
    });

    test('lists the notes found late while the score waited', () {
      final run = _run(_score(), verdicts: {3: late}, wait: true);
      expect(run.allSlow, isTrue);
      expect(run.mistakes.single.reactionMs, 810);
      expect(run.measuresPlayed(wait: true), const PracticePassage(0, 3));
      expect(run.measuresPlayed(wait: false), isNull);
    });

    test('while the score waits, two wrong notes in a row are one mistake', () {
      final run = _run(
        _score(),
        wait: true,
        wrong: [_wrong(65, 500, wait: true), _wrong(66, 500, wait: true)],
      );
      expect(run.mistakes.single.count, 1);
      expect(run.mistakes.single.expected.single.pitch, 61);
    });

    test('a kit stroke in excess never stands for another piece', () {
      final run = _run(
        _score(percussion: true),
        verdicts: {0: missed},
        wrong: [_wrong(38, 20)],
      );
      expect(
        [for (final m in run.mistakes) m.kind],
        [MistakeKind.missed, MistakeKind.wrong],
      );
      expect(run.mistakes.last.expected, isEmpty);
    });

    test('offers the hardest measures outside the passage', () {
      final run = _run(
        _score(measures: 8),
        verdicts: {
          for (final i in [0, 1, 2, 12, 24, 25, 28]) i: missed,
        },
      );
      expect(run.passage, const PracticePassage(0, 1));
      expect(run.otherMeasures(), [6, 3]);
    });

    test('draws the pass of a repeat that went worst', () {
      final score = _score(measures: 5, writtenMeasureOf: [0, 1, 0, 1, 2]);
      final run = _run(score, verdicts: {9: missed, 10: missed, 13: missed});
      expect(run.slotsFor(run.passage), [2, 3]);
      expect(run.slotsFor(const PracticePassage(2, 2)), [4]);
    });

    test('draws the first measures of a run without mistakes', () {
      expect(_run(_score()).slotsFor(null), [0, 1]);
      expect(_run(_score(measures: 1)).slotsFor(null), [0]);
      // Too few to propose a passage, but worth showing.
      expect(_run(_score(), verdicts: {9: late}).slotsFor(null), [1, 2]);
    });
  });

  test('the strokes of each kit piece, early and late', () {
    final run = _run(
      _score(percussion: true),
      verdicts: {0: late, 2: late, 4: late, 6: missed, 8: late, 10: late},
    );
    final timing = run.timingByPiece(drumPieceIdOf);
    final kick = timing.firstWhere((t) => t.pieceId == kKickPieceId);
    expect(kick.total, 8);
    expect(kick.missed, 1);
    expect(kick.averageMs, closeTo(118 * 5 / 7, .01));
    expect(kick.isOff, isTrue);
    expect(timing.last.isOff, isFalse);
  });

  group('beat', () {
    test('counts from one, with the half after it', () {
      final score = _score();
      expect(score.beatAt(2000, 1), (beat: 1, half: false));
      expect(score.beatAt(3250, 1), (beat: 3, half: true));
      expect(score.beatAt(3990, 1), (beat: 4, half: false));
    });

    test('of an upbeat counts from the end of the measure', () {
      const score = ReplayScore(
        notes: [],
        bpm: 120,
        songEndMs: 4500,
        keyFifths: 0,
        beats: 4,
        beatType: 4,
        measureStartMs: [0, 500, 2500],
      );
      expect(score.beatAt(0, 0), (beat: 4, half: false));
    });
  });

  test('the player hears what they played, not the score', () {
    final score = _score(measures: 1);
    final run = _run(
      score,
      verdicts: {0: missed, 1: late},
      sustain: {2: .5, 3: .01},
      wrong: [_wrong(70, 100)],
    );
    final played = playedNotesOf(score, run.result);
    expect([for (final n in played) n.pitch], [70, 61, 62, 63]);
    expect(played[1].startMs, 618);
    expect(played[2].durationMs, 250);
    expect(played[3].durationMs, 80);
  });
}
