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
import 'package:music/services/audio_service.dart';
import 'package:music/services/clock_service.dart';
import 'package:music/services/midi_service.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/state/notation_data.dart';
import 'package:music/state/notation_notifier.dart';
import 'package:music/state/notation_playback.dart';
import 'package:music/state/note_ornament.dart';
import 'package:music/state/performance_scoring.dart';
import 'package:music/state/performance_scoring_core.dart';
import 'package:music/state/player_data.dart';
import 'package:music/state/player_notifier.dart';
import 'package:music/state/session_summary.dart';

import '../support/fakes.dart';
import '../support/ornament_fakes.dart';
import '../support/prefs_fakes.dart';

const _f = 78, _g = 79, _e = 76, _bass = 54;

class _Clock implements Clock {
  int now = 0;
  @override
  int nowMs() => now;
}

class _FixedNotation extends Notation {
  _FixedNotation(this._kind);
  final OrnamentKind _kind;
  @override
  NotationData build() => NotationData(document: trillDocument(_kind));
}

ScoreClocks _at(num ms) => (emission: ms.toDouble(), heard: ms.toDouble());

/// Bar 10 of the Prelude in E minor: an ornamented F sharp (2000 to 3500 ms)
/// over a bass note, then an E (3750) and a printed F sharp (3875).
void main() {
  late _Clock clock;
  late ProviderContainer container;

  setUp(() => clock = _Clock());

  group('played along', () {
    PerformanceScorer scorer() =>
        container.read(performanceScorerProvider.notifier);

    void start(OrnamentKind kind, {List<TimedNote>? notes}) {
      container = ProviderContainer(
        overrides: [clockProvider.overrideWithValue(clock)],
      );
      addTearDown(container.dispose);
      container.listen(performanceScorerProvider, (_, _) {});
      scorer().startRun(
        pieceId: 'p',
        title: 'Piece',
        hands: 'right',
        speed: 1,
        notes:
            notes ??
            [
              for (final n in notationToTimedNotes(trillDocument(kind)).notes)
                if (n.staff == 1) n,
            ],
      );
    }

    /// Presses each key at its time for [held] ms, the clock going on.
    SessionResult play(
      List<(int, num)> presses, {
      num held = 60,
      num to = 4200,
    }) {
      final events = [
        for (final (pitch, at) in presses) ...[
          (at, pitch, true),
          (at + held, pitch, false),
        ],
        for (var ms = 1500; ms <= to; ms += 16) (ms, 0, true),
      ]..sort((a, b) => a.$1.compareTo(b.$1));
      for (final (at, pitch, down) in events) {
        if (pitch == 0) {
          scorer().tick(_at(at), waitMode: false);
        } else if (down) {
          scorer().noteOn(pitch, _at(at), waitMode: false);
        } else {
          scorer().noteOff(pitch, _at(at));
        }
      }
      scorer().finishRun(_at(to), waitMode: false);
      return container.read(performanceScorerProvider).lastResult!;
    }

    NoteJudgment judged(SessionResult result, int startMs) =>
        result.notes.singleWhere((n) => !n.wrong && n.startMs == startMs);

    List<(int, num)> alternating(int first, int second, {int from = 2000}) => [
      for (var i = 0; from + i * 80 < 3480; i++)
        (i.isEven ? first : second, from + i * 80),
    ];
    const after = [(_e, 3750), (_f, 3875)];

    test('the written note alone is right', () {
      start(OrnamentKind.trill);
      scorer().noteOn(_f, _at(2000), waitMode: false);
      for (var ms = 2000; ms < 3500; ms += 16) {
        scorer().tick(_at(ms), waitMode: false);
      }
      scorer().noteOff(_f, _at(3500));
      final result = play(after);
      expect(result.wrongNotes, 0);
      expect(judged(result, 2000).verdict, TimingVerdict.perfect);
      expect(judged(result, 2000).sustainRatio, 1);
    });

    test('a whole trill is right, and held to the end', () {
      start(OrnamentKind.trill);
      final result = play([...alternating(_f, _g), ...after]);
      expect(result.wrongNotes, 0);
      expect(judged(result, 2000).verdict, TimingVerdict.perfect);
      expect(judged(result, 2000).sustainRatio, 1);
      expect(result.bestCombo, 3);
      // The F sharp of the bar that follows is its own note.
      expect(judged(result, 3750).verdict, TimingVerdict.perfect);
      expect(judged(result, 3875).verdict, TimingVerdict.perfect);
      expect(judged(result, 3875).timingOffsetMs, 0);
    });

    test('its last notes do not play the F sharp that follows', () {
      start(OrnamentKind.trill);
      final result = play(alternating(_f, _g));
      expect(judged(result, 3875).verdict, TimingVerdict.missed);
    });

    test('a trill left half way is not held', () {
      start(OrnamentKind.trill);
      final result = play([
        for (final p in alternating(_f, _g))
          if (p.$2 < 2600) p,
        ...after,
      ]);
      expect(judged(result, 2000).sustainRatio, closeTo(.41, .05));
    });

    test('it may start on the other note, which gives its time', () {
      start(OrnamentKind.trill);
      final result = play([...alternating(_g, _f, from: 2020), ...after]);
      expect(result.wrongNotes, 0);
      expect(judged(result, 2000).timingOffsetMs, 20);
      expect(judged(result, 2000).verdict, TimingVerdict.perfect);
    });

    test('a slow start on the other note does not miss the written one', () {
      start(OrnamentKind.trill);
      final result = play([(_g, 2010), (_f, 2400), ...after], held: 300);
      expect(result.wrongNotes, 0);
      expect(judged(result, 2000).verdict, TimingVerdict.perfect);
    });

    test('the other note without the written one is a miss, not a mistake', () {
      start(OrnamentKind.trill);
      final result = play([(_g, 2000), ...after]);
      expect(result.wrongNotes, 0);
      expect(judged(result, 2000).verdict, TimingVerdict.missed);
    });

    test('another key is wrong, and so is its note outside of its time', () {
      start(OrnamentKind.trill);
      final result = play([(_g, 1700), (_f, 2000), (80, 2500), (_g, 3600)]);
      expect(result.wrongNotes, 3);
    });

    for (final (kind, keys) in [
      (OrnamentKind.mordent, [_f, _g, _f]),
      (OrnamentKind.lowerMordent, [_f, _e, _f]),
      (OrnamentKind.turn, [_g, _f, _e, _f]),
    ]) {
      test('a ${kind.name} as written is right', () {
        start(kind);
        for (final (i, key) in keys.indexed) {
          scorer().noteOn(key, _at(2000 + i * 70), waitMode: false);
          if (i < keys.length - 1) {
            scorer().noteOff(key, _at(2060 + i * 70));
          }
        }
        for (var ms = 2300; ms < 3500; ms += 16) {
          scorer().tick(_at(ms), waitMode: false);
        }
        scorer().noteOff(keys.last, _at(3490));
        final result = play(after);
        expect(result.wrongNotes, 0);
        expect(judged(result, 2000).verdict, TimingVerdict.perfect);
        expect(judged(result, 2000).sustainRatio, 1);
        expect(judged(result, 3750).verdict, TimingVerdict.perfect);
      });
    }

    group('with the same key right after it', () {
      final trill = notationToTimedNotes(
        trillDocument(),
      ).notes.firstWhere((n) => n.ornament != null);
      final next = TimedNote(
        pitch: _g,
        startMs: trill.startMs + trill.durationMs,
        durationMs: 500,
      );

      test('the last note held on into it plays it', () {
        start(OrnamentKind.trill, notes: [trill, next]);
        final result = play([(_f, 2000), (_g, 3470)], held: 400);
        expect(result.wrongNotes, 0);
        expect(judged(result, 3500).timingOffsetMs, -30);
        expect(judged(result, 3500).verdict, TimingVerdict.perfect);
      });

      test('let go before, or struck too early, it does not', () {
        for (final (at, held) in [(3420, 60), (3300, 500)]) {
          start(OrnamentKind.trill, notes: [trill, next]);
          final result = play([(_f, 2000), (_g, at)], held: held);
          expect(judged(result, 3500).verdict, TimingVerdict.missed);
        }
      });
    });
  });

  group('waiting for the player', () {
    Player player() => container.read(playerProvider.notifier);
    PlayerData data() => container.read(playerProvider);
    ScoringData score() => container.read(performanceScorerProvider);

    Future<void> open(OrnamentKind kind) async {
      container = ProviderContainer(
        overrides: [
          clockProvider.overrideWithValue(clock),
          midiServiceProvider.overrideWithValue(FakeMidiService()),
          audioServiceProvider.overrideWithValue(RecordingAudioService()),
          preferencesServiceProvider.overrideWithValue(
            FakePreferencesService(),
          ),
          notationProvider.overrideWith(() => _FixedNotation(kind)),
        ],
      );
      addTearDown(container.dispose);
      container
        ..listen(playerProvider, (_, _) {})
        ..listen(performanceScorerProvider, (_, _) {});
      await Future<void>.delayed(Duration.zero);
      player().arm();
    }

    void run(int ms) {
      for (var i = 0; i < ms ~/ 10; i++) {
        player().advance(10);
      }
    }

    test('a trill never opens the F sharp that follows', () async {
      await open(OrnamentKind.trill);
      player()
        ..noteOn(_f)
        ..noteOn(_bass);
      for (var i = 0; i < 18; i++) {
        run(40);
        player().noteOff(i.isEven ? _f : _g);
        player().noteOn(i.isEven ? _g : _f);
        run(40);
      }
      // One of its notes is still down.
      run(800);
      expect(data().elapsedMs, afterTrillMs);
      player().noteOn(_e);
      run(500);
      expect(data().elapsedMs, afterTrillMs + 125);
      expect(data().blocked, isTrue, reason: 'it waits for a new attack');
      player()
        ..noteOff(_f)
        ..noteOn(_f);
      run(2000);
      expect(score().lastResult!.wrongNotes, 0);
      expect(
        score().lastResult!.notes.map((n) => n.verdict),
        isNot(contains(TimingVerdict.missed)),
      );
    });

    test('starting on the other note waits for the written one', () async {
      await open(OrnamentKind.trill);
      player().noteOn(_bass);
      run(200);
      expect(data().elapsedMs, trillStartMs);
      player().noteOn(_g);
      run(200);
      expect(data().elapsedMs, trillStartMs);
      expect(score().combo, 1);
      player().noteOn(_f);
      run(200);
      expect(data().elapsedMs, greaterThan(trillStartMs));
      expect(score().combo, 2);
    });

    test('another key is wrong at the gate', () async {
      await open(OrnamentKind.mordent);
      player()
        ..noteOn(_bass)
        ..noteOn(_e);
      expect(score().combo, 0);
    });
  });
}
