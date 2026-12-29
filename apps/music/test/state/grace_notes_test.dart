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

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/services/clock_service.dart';
import 'package:music/state/grace_notes.dart';
import 'package:music/state/performance_scoring.dart';
import 'package:music/state/performance_scoring_core.dart';
import 'package:music/state/player_data.dart';
import 'package:music/state/session_summary.dart';

const _a = 69, _b = 71, _c = 73, _bass = 45;

TimedNote _note(
  int pitch,
  int at,
  int ms, {
  bool grace = false,
  int staff = 1,
}) => TimedNote(
  pitch: pitch,
  startMs: at,
  durationMs: ms,
  staff: staff,
  diatonic: 34,
  isGrace: grace,
);

/// An A, then a small B played just before a C sharp, over a bass note.
final _notes = [
  _note(_a, 0, 940),
  _note(_b, 940, 60, grace: true),
  _note(_c, 1000, 500),
  _note(_bass, 1000, 500, staff: 2),
  _note(_b, 2000, 500),
];

PlayerData _player(double at, {bool wait = true}) =>
    PlayerData(notes: _notes, elapsedMs: at, waitMode: wait);

class _Clock implements Clock {
  @override
  int nowMs() => 0;
}

ScoreClocks _at(num ms) => (emission: ms.toDouble(), heard: ms.toDouble());

void main() {
  test('a piece without small notes keeps its own list', () {
    final notes = [_note(_a, 0, 500)];
    expect(splitGraceNotes(notes).asked, same(notes));
  });

  group('the piece', () {
    test('does not stop at a small note', () {
      expect(_player(0).nextOnsetAfter(0), 1000);
      expect(_player(940).onsetPitchesAt(940), isEmpty);
      expect(_player(1000).onsetPitchesAt(1000), {_c, _bass});
    });

    test('shows its key as one the player may press', () {
      final waiting = _player(1000);
      expect(waiting.expectedKeys, {_c, _bass});
      expect(waiting.optionalNotes.single.note.pitch, _b);
      expect(_player(950, wait: false).optionalNotes.single.note.pitch, _b);
      expect(_player(1200, wait: false).optionalNotes, isEmpty);
    });

    test('takes its key, held on, for itself alone', () {
      expect(_player(1000).spentOnOrnament(_b), isTrue);
      expect(_player(1990).spentOnOrnament(_b), isFalse);
    });

    test('a last small note leads nowhere', () {
      final alone = splitGraceNotes([_note(_b, 100, 60, grace: true)]);
      expect(alone.asked, isEmpty);
      expect(alone.graces.single.decoratedMs, 160);
    });
  });

  group('the score', () {
    SessionResult play(List<(int, num)> presses, {bool wait = false}) {
      final container = ProviderContainer(
        overrides: [clockProvider.overrideWithValue(_Clock())],
      );
      addTearDown(container.dispose);
      container.listen(performanceScorerProvider, (_, _) {});
      final scorer = container.read(performanceScorerProvider.notifier)
        ..startRun(
          pieceId: 'p',
          title: 'Piece',
          hands: 'both',
          speed: 1,
          notes: _notes,
        );
      for (final (pitch, at) in presses) {
        scorer
          ..tick(_at(at), waitMode: wait)
          ..noteOn(pitch, _at(at), waitMode: wait);
      }
      scorer.finishRun(_at(2600), waitMode: wait);
      return container.read(performanceScorerProvider).lastResult!;
    }

    const written = [(_a, 0), (_c, 1000), (_bass, 1000), (_b, 2000)];

    for (final wait in [false, true]) {
      test('left out, nothing is missed (wait: $wait)', () {
        final result = play(written, wait: wait);
        expect(result.notes, hasLength(4));
        expect(result.wrongNotes, 0);
        expect(
          result.notes.map((n) => n.verdict),
          everyElement(TimingVerdict.perfect),
        );
        // The mistakes are shown on the whole list.
        expect(result.notes.map((n) => n.noteIndex), {0, 2, 3, 4});
      });

      test('played, it is not wrong (wait: $wait)', () {
        final result = play([
          written.first,
          (_b, wait ? 1000 : 940),
          ...written.skip(1),
        ], wait: wait);
        expect(result.wrongNotes, 0);
        expect(result.bestCombo, 4);
      });
    }

    test('another key stays wrong', () {
      final result = play([written.first, (72, 940), ...written.skip(1)]);
      expect(result.wrongNotes, 1);
    });
  });
}
