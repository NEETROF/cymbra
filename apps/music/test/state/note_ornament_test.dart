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
import 'package:music/state/note_ornament.dart';
import 'package:music/state/notation_playback.dart';
import 'package:music/state/player_data.dart';
import 'package:music/widgets/reading_aid.dart';

import '../support/ornament_fakes.dart';

PlayerData _data(OrnamentKind? kind, {double at = trillStartMs}) {
  final playback = notationToTimedNotes(trillDocument(kind));
  return PlayerData(
    notes: playback.notes,
    songEndMs: playback.songEndMs,
    measureStartMs: playback.measureStartMs,
    elapsedMs: at,
    waitMode: false,
  );
}

void main() {
  test('a sign gives the notes to play, in order', () {
    List<int> played(OrnamentKind kind) => [
      for (final n in notationToTimedNotes(
        trillDocument(kind),
      ).notes.firstWhere((n) => n.ornament != null).ornament!.played)
        n.pitch,
    ];
    expect(played(OrnamentKind.trill), [78, 79]);
    expect(played(OrnamentKind.mordent), [78, 79, 78]);
    expect(played(OrnamentKind.lowerMordent), [78, 76, 78]);
    expect(played(OrnamentKind.turn), [79, 78, 76, 78]);
  });

  test('its notes are the written one and its neighbours', () {
    final turn = notationToTimedNotes(
      trillDocument(OrnamentKind.turn),
    ).notes.firstWhere((n) => n.ornament != null).ornament!;
    expect([76, 77, 78, 79, 80].where(turn.holds), [76, 78, 79]);
    expect(turn.shownNeighbour, isNull);
  });

  group('the neighbour key', () {
    Iterable<int> optional(PlayerData data) =>
        data.optionalNotes.map((o) => o.note.pitch);

    test('is shown while the note is awaited or played, never required', () {
      final waiting = _data(
        OrnamentKind.trill,
      ).copyWith(waitMode: true, blocked: true);
      expect(waiting.expectedKeys, isNot(contains(79)));
      expect(optional(waiting), [79]);
      expect(optional(_data(OrnamentKind.trill, at: trillEndMs - 1)), [79]);
      expect(optional(_data(OrnamentKind.trill, at: trillEndMs + 10)), isEmpty);
      expect(optional(_data(OrnamentKind.trill, at: 1000)), isEmpty);
      expect(optional(_data(OrnamentKind.lowerMordent)), [76]);
      expect(optional(_data(OrnamentKind.turn)), isEmpty);
      expect(optional(_data(null)), isEmpty);
    });

    test('is not shown for a hand that is not played', () {
      expect(
        optional(_data(OrnamentKind.trill).copyWith(selectedHands: Hand.left)),
        isEmpty,
      );
    });

    test('has its name with the others', () {
      final names = readingAidNames(
        _data(OrnamentKind.trill).copyWith(waitMode: true, blocked: true),
        solfege: true,
        frenchRe: true,
      );
      expect(names[79], 'Sol');
    });

    test('is always on the keyboard', () {
      final data = _data(OrnamentKind.trill);
      for (final range in KeyboardRangeMode.values) {
        final (:low, :high) = data
            .copyWith(keyboardRange: range)
            .keyboardBounds;
        if (range == KeyboardRangeMode.keys25) continue;
        expect(low, lessThanOrEqualTo(79));
        expect(high, greaterThanOrEqualTo(79));
      }
    });
  });
}
