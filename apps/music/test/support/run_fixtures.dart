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

import 'package:music/src/rust/api/musicxml.dart' show BeamState, HeadClass;
import 'package:music/state/performance_scoring_core.dart';
import 'package:music/state/player_data.dart';
import 'package:music/state/run_review.dart';
import 'package:music/state/session_summary.dart';

/// The runs of the end-of-piece drawings: a piano piece of 32 measures, and a
/// drum groove of 8.

/// Notes, missed ones and late ones in each measure of the piano piece.
const _minuet = [
  (9, 0, 0), (4, 0, 0), (6, 0, 0), (4, 0, 0), (6, 0, 0), (6, 0, 0), //
  (8, 0, 0), (7, 0, 0), (7, 0, 0), (6, 0, 0), (6, 0, 0), (8, 4, 1),
  (7, 3, 2), (7, 0, 0), (8, 0, 0), (3, 0, 0), (6, 0, 0), (6, 0, 0),
  (8, 0, 0), (6, 0, 0), (7, 0, 4), (6, 0, 0), (6, 0, 0), (4, 0, 0),
  (7, 0, 0), (7, 0, 0), (6, 0, 0), (6, 0, 2), (8, 0, 0), (6, 0, 0),
  (7, 0, 0), (6, 0, 0),
];
const _beat = 500;

/// How a note went, in the fixture.
enum Went { well, missed, late, early, short }

typedef _Note = ({TimedNote note, Went went});

_Note _note(
  int measure,
  double beat,
  int pitch,
  double quarters, {
  bool left = false,
  Went went = Went.well,
  List<BeamState> beams = const [],
}) => (
  note: TimedNote(
    pitch: pitch,
    startMs: ((measure * 3 + beat) * _beat).round(),
    durationMs: (quarters * _beat).round(),
    staff: left ? 2 : 1,
    voice: left ? 5 : 1,
    clefSign: left ? 'F' : 'G',
    clefLine: left ? 4 : 2,
    quarters: quarters,
    beams: beams,
    noteType: quarters == 2 ? 'half' : (quarters == 1 ? 'quarter' : 'eighth'),
  ),
  went: went,
);

const _start = [BeamState.begin];
const _middle = [BeamState.continue_];
const _end = [BeamState.end];

/// The two measures of the drawings.
List<_Note> _drawn() => [
  _note(11, 0, 79, 1, went: Went.missed),
  _note(11, 1, 67, 1, went: Went.missed),
  _note(11, 2, 67, 1, went: Went.missed),
  _note(11, 0, 59, 1, left: true, went: Went.late),
  _note(11, 1, 60, .5, left: true, went: Went.missed, beams: _start),
  _note(11, 1.5, 59, .5, left: true, beams: _middle),
  _note(11, 2, 57, .5, left: true, beams: _middle),
  _note(11, 2.5, 55, .5, left: true, beams: _end),
  _note(12, 0, 72, 1),
  _note(12, 1, 74, .5, went: Went.missed, beams: _start),
  _note(12, 1.5, 72, .5, went: Went.missed, beams: _middle),
  _note(12, 2, 71, .5, went: Went.late, beams: _middle),
  _note(12, 2.5, 69, .5, beams: _end),
  _note(12, 0, 57, 2, left: true, went: Went.missed),
  _note(12, 2, 54, 1, left: true, went: Went.late),
];

/// Each run of the piano drawings.
enum PianoRun { passage, perfect, few, slow, twoScores, waiting }

ReplayScore _pianoScore(List<_Note> notes) => ReplayScore(
  notes: [for (final n in notes) n.note],
  bpm: 120,
  songEndMs: 32.0 * 3 * _beat,
  keyFifths: 1,
  beats: 3,
  beatType: 4,
  measureStartMs: [for (var m = 0; m < 32; m++) m * 3 * _beat],
);

RunReview pianoRun(PianoRun run) {
  final notes = <_Note>[
    for (final (m, (count, _, late)) in _minuet.indexed)
      if (m == 11 || m == 12)
        ..._drawn().where((n) => n.note.startMs ~/ (3 * _beat) == m)
      else
        for (var i = 0; i < count; i++)
          _note(
            m,
            i * 3 / count,
            67 + i % 5,
            .5,
            went: i < late ? Went.late : Went.well,
          ),
  ];
  Went went(int i) => switch (run) {
    PianoRun.passage || PianoRun.twoScores => notes[i].went,
    PianoRun.perfect => Went.well,
    // One missed, one late.
    PianoRun.few || PianoRun.slow => switch (notes[i].note) {
      final n when n.startMs == 34 * _beat && n.staff == 2 => Went.missed,
      final n when n.startMs == 38 * _beat && n.staff == 1 => Went.late,
      _ => Went.well,
    },
    PianoRun.waiting =>
      notes[i].went == Went.well
          ? Went.well
          : (i.isEven || notes[i].note.pitch == 74 ? Went.late : Went.well),
  };
  bool wait(int i) => switch (run) {
    PianoRun.twoScores => notes[i].note.startMs >= 48 * _beat,
    PianoRun.waiting => true,
    _ => false,
  };
  return RunReview.of(
    _pianoScore(notes),
    SessionResult.fromJudgments(
      pieceId: 'c1',
      title: 'Menuet en sol',
      hands: 'both',
      judgments: [
        for (final (i, n) in notes.indexed)
          _judge(
            i,
            n.note,
            went(i),
            wait: wait(i),
            good: run != PianoRun.perfect && i % 3 == 0 || i % 11 == 0,
          ),
      ],
      bestCombo: 90,
      playedAtMs: 0,
      speed: run == PianoRun.slow ? .8 : 1,
    ),
  );
}

NoteJudgment _judge(
  int index,
  TimedNote note,
  Went went, {
  bool wait = false,
  bool good = false,
  double? offset,
  bool drum = false,
}) {
  // The microphone and the keyboard never miss a note the score waits for.
  final missed = went == Went.missed && !wait;
  final verdict = missed
      ? TimingVerdict.missed
      : switch (went) {
          Went.late || Went.missed => TimingVerdict.late,
          Went.early => TimingVerdict.early,
          _ => good ? TimingVerdict.good : TimingVerdict.perfect,
        };
  final distance =
      offset ??
      switch (verdict) {
        TimingVerdict.late => 118.0,
        TimingVerdict.early => -110.0,
        TimingVerdict.good => 52.0,
        _ => index.isEven ? 9.0 : -14.0,
      };
  return NoteJudgment(
    noteIndex: index,
    pitch: note.pitch,
    startMs: note.startMs,
    waitMode: wait,
    verdict: verdict,
    timingOffsetMs: missed || wait ? null : distance,
    reactionMs: wait
        ? switch (verdict) {
            TimingVerdict.late => 810,
            TimingVerdict.good => 190,
            _ => 85,
          }
        : null,
    sustainRatio: drum ? null : (missed ? 0 : (went == Went.short ? .42 : .92)),
  );
}

/// The passage of the drawings, one of its notes having gone otherwise.
RunReview pianoRunWith({int? wrongPitch, bool short = false}) {
  final base = pianoRun(PianoRun.passage);
  // The second beat of measure 13 in the right hand, or the third in the left.
  final at = short ? 38 * _beat : 37 * _beat;
  final staff = short ? 2 : 1;
  return RunReview.of(
    base.score,
    SessionResult.fromJudgments(
      pieceId: 'c1',
      title: 'Menuet en sol',
      hands: 'both',
      judgments: [
        for (final j in base.result.notes)
          if (short &&
              j.startMs == at &&
              base.score.notes[j.noteIndex].staff == staff)
            _judge(j.noteIndex, base.score.notes[j.noteIndex], Went.short)
          else
            j,
        if (wrongPitch != null)
          NoteJudgment(
            noteIndex: -1,
            pitch: wrongPitch,
            startMs: at,
            waitMode: false,
            verdict: TimingVerdict.missed,
            wrong: true,
          ),
      ],
      bestCombo: 90,
      playedAtMs: 0,
      speed: 1,
    ),
  );
}

/// Each run of the drum drawings.
enum DrumRun { passage, perfect, few, slow, twoScores }

RunReview drumRun(DrumRun run) {
  const bar = 4 * _beat;
  final notes = <TimedNote>[];
  void add(int measure, double beat, int pitch, List<BeamState> beams) =>
      notes.add(
        TimedNote(
          pitch: pitch,
          startMs: (measure * bar + beat * _beat).round(),
          durationMs: _beat ~/ 2,
          staff: 1,
          voice: pitch == 36 ? 2 : 1,
          clefSign: 'percussion',
          clefLine: 2,
          noteType: beams.isEmpty ? 'quarter' : 'eighth',
          quarters: beams.isEmpty ? 1 : .5,
          beams: beams,
          headClass: pitch == 36 || pitch == 38
              ? HeadClass.oval
              : (pitch == 46 ? HeadClass.xOpen : HeadClass.x),
          diatonic: switch (pitch) {
            36 => 31,
            38 => 35,
            _ => 39,
          },
        ),
      );
  for (var m = 0; m < 8; m++) {
    for (var i = 0; i < 8; i++) {
      final beams = switch (i % 4) {
        0 => _start,
        3 => _end,
        _ => _middle,
      };
      final crash = i == 0 && (m == 0 || m == 4);
      add(m, i / 2, crash ? 49 : (i == 7 && m.isOdd ? 46 : 42), beams);
      if (i == 2 || i == 6) add(m, i / 2, 38, beams);
      if (i == 0) add(m, 0, 36, const []);
      if (i == 4) add(m, 2, 36, _start);
      if (i == 5) add(m, 2.5, 36, _end);
    }
  }
  final judgments = <NoteJudgment>[];
  for (final (i, note) in notes.indexed) {
    final measure = note.startMs ~/ bar;
    final kick = note.pitch == 36;
    final went = switch (run) {
      DrumRun.perfect => Went.well,
      DrumRun.few ||
      DrumRun.slow => i == 45 ? Went.missed : (i == 31 ? Went.late : Went.well),
      _ => switch ((measure, i % 13)) {
        (2 || 3, 3 || 8 || 10) => Went.missed,
        (2 || 3, _) when kick && note.startMs % bar == 0 => Went.missed,
        (2 || 3, 7) => Went.early,
        (2 || 3, 1) when kick => Went.late,
        (_, 5) => measure.isOdd ? Went.missed : Went.late,
        _ => Went.well,
      },
    };
    final offset =
        kick && run == DrumRun.passage || kick && run == DrumRun.twoScores
        ? 48.0 + (i * 37) % 60
        : ((i * 53) % 97) - 48.0;
    final calm = run != DrumRun.passage && run != DrumRun.twoScores;
    judgments.add(
      _judge(
        i,
        note,
        went != Went.well || calm || offset.abs() <= 90 ? went : Went.late,
        wait: run == DrumRun.twoScores && measure > 3,
        good: offset.abs() > 40 && !calm,
        offset: went == Went.well ? (calm ? offset / 2 : offset) : null,
        drum: true,
      ),
    );
  }
  return RunReview.of(
    ReplayScore(
      notes: notes,
      bpm: 120,
      songEndMs: 8.0 * bar,
      keyFifths: 0,
      beats: 4,
      beatType: 4,
      measureStartMs: [for (var m = 0; m < 8; m++) m * bar],
      isPercussion: true,
    ),
    SessionResult.fromJudgments(
      pieceId: 'd1',
      title: 'Groove ouvert',
      hands: 'both',
      judgments: [
        ...judgments,
        if (run == DrumRun.passage)
          for (var i = 0; i < 6; i++)
            NoteJudgment(
              noteIndex: -1,
              pitch: 42,
              startMs: 6 * bar + 200 + i * 300,
              waitMode: false,
              verdict: TimingVerdict.missed,
              wrong: true,
            ),
      ],
      bestCombo: 20,
      playedAtMs: 0,
      speed: run == DrumRun.slow ? .8 : 1,
      percussion: true,
    ),
  );
}
