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

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/state/drums_access.dart';
import 'package:music/state/instrument_context.dart';
import 'package:music/state/now_provider.dart';
import 'package:music/state/performance_scoring_core.dart';
import 'package:music/state/practice_places.dart';
import 'package:music/state/recent_pieces.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/state/session_notifier.dart';
import 'package:music/state/session_summary.dart';

import '../support/prefs_fakes.dart';

const PracticeSteps _steps = (free: 60, mastered: 90);

CatalogEntry _entry(String id) => CatalogEntry(
  id: id,
  title: id,
  composer: '',
  level: PracticeLevel.beginner,
);

PlayedPiece _piece(
  String id, {
  double? best,
  bool place = false,
  AppInstrument instrument = AppInstrument.keyboard,
}) => PlayedPiece(
  entry: _entry(id),
  instrument: instrument,
  playedAt: DateTime(2026, 12, 27),
  best: best,
  holdsPlace: place,
);

RunCount _run(
  double score, {
  RunPart? part,
  bool atSpeed = true,
  bool withoutWait = true,
}) => RunCount(
  score: score,
  part: part,
  atSpeed: atSpeed,
  withoutWait: withoutWait,
);

final _now = DateTime(2026, 12, 28);

const RunPart _right = (hand: 'right', muted: {});

SessionResult _result({
  String hands = 'both',
  double speed = 1,
  bool wait = false,
}) => SessionResult.fromJudgments(
  pieceId: 'a',
  title: 'a',
  hands: hands,
  judgments: [
    NoteJudgment(
      noteIndex: 0,
      pitch: 60,
      startMs: 0,
      waitMode: wait,
      verdict: TimingVerdict.perfect,
      sustainRatio: 1,
    ),
  ],
  bestCombo: 1,
  playedAtMs: 0,
  speed: speed,
);

List<String> _held(List<PlayedPiece> pieces) => [
  for (final p in pieces)
    if (p.holdsPlace) p.entry.id,
];

void main() {
  group('the steps', () {
    PlayedPiece after(RunCount run) =>
        _piece('a', place: true).withRun(run, DateTime(2026, 12, 28), _steps);

    test('a place frees itself at 60 %, as shown', () {
      expect(after(_run(59)).holdsPlace, isTrue);
      expect(after(_run(59.4)).holdsPlace, isTrue);
      expect(after(_run(59.5)).holdsPlace, isFalse, reason: 'shown as 60 %');
      expect(after(_run(60)).holdsPlace, isFalse);
    });

    test('at any speed, waiting or not', () {
      final slow = _run(63, atSpeed: false, withoutWait: false);
      expect(after(slow).holdsPlace, isFalse);
      expect(after(slow).best, 63);
    });

    test('mastered at 90 %, at normal speed and without waiting', () {
      expect(after(_run(89.4)).mastered, isFalse);
      expect(after(_run(90)).mastered, isTrue);
      expect(after(_run(94, atSpeed: false)).mastered, isFalse);
      expect(after(_run(97, withoutWait: false)).mastered, isFalse);
      expect(after(_run(95, part: _right)).mastered, isFalse);
    });

    test('once mastered, always so', () {
      final piece = after(
        _run(91),
      ).withRun(_run(20), DateTime(2026, 12, 29), _steps);
      expect(piece.mastered, isTrue);
      expect(piece.best, 91);
      expect(groupOf(piece, _steps), PieceGroup.mastered);
    });

    test('one hand is kept apart, and frees nothing', () {
      final piece = after(_run(85, part: _right));
      expect(piece.holdsPlace, isTrue);
      expect(piece.best, isNull);
      expect(piece.partBest, (part: _right, score: 85.0));
      expect(piece.tryCount, 1);
      expect(piece.tries.single.way, PlayedWay.rightHand);
      final lower = piece.withRun(
        _run(40, part: _right),
        DateTime(2026, 12, 29),
        _steps,
      );
      expect(lower.partBest!.score, 85);
    });

    test(
      'the best of each hand is kept, and nothing of one is the other’s',
      () {
        const RunPart left = (hand: 'left', muted: {});
        var piece = _piece('a');
        for (final (score, part) in [
          (76.0, _right), (49.0, left), (92.0, _right), //
          (81.0, left), (70.0, _right), (63.0, null),
        ]) {
          piece = piece.withRun(
            _run(score, part: part),
            DateTime(2026, 12, 29),
            _steps,
          );
        }
        expect(piece.bestOf(PlayedWay.rightHand), 92);
        expect(piece.bestOf(PlayedWay.leftHand), 81);
        expect(piece.bestOf(PlayedWay.whole), 63);
        expect(piece.bestOf(PlayedWay.partOfKit), isNull);
        expect(piece.partBest!.score, 92);
        expect(piece.tries.map((t) => t.score), [76, 49, 92, 81, 70, 63]);
      },
    );

    test('a good hand after the place was freed is not what freed it', () {
      final freed = after(_run(64));
      expect(freed.justFreed(_steps), isTrue);
      final hand = freed.withRun(
        _run(85, part: _right),
        DateTime(2026, 12, 29),
        _steps,
      );
      expect(hand.justFreed(_steps), isFalse);
    });

    test('a hand good enough first does not hide that the place is freed', () {
      final piece = after(
        _run(85, part: _right),
      ).withRun(_run(64), DateTime(2026, 12, 29), _steps);
      expect(piece.justFreed(_steps), isTrue);
    });

    test('the last twenty tries are kept, and all are counted', () {
      var piece = _piece('a');
      for (var i = 1; i <= 34; i++) {
        piece = piece.withRun(_run(i / 1), DateTime(2026, 1, i), _steps);
      }
      expect(piece.tryCount, 34);
      expect(piece.tries, hasLength(20));
      expect(piece.tries.first.score, 15);
      expect(piece.tries.last.score, 34);
    });

    test('each piece is in one group', () {
      expect(groupOf(_piece('a', place: true), _steps), PieceGroup.inProgress);
      expect(groupOf(_piece('a', best: 35), _steps), PieceGroup.setAside);
      expect(groupOf(_piece('a', best: 78), _steps), PieceGroup.toPolish);
      expect(
        groupOf(_piece('a', best: 94), _steps),
        PieceGroup.toPolish,
        reason: 'nothing says how it was played',
      );
    });
  });

  group('what a run counts for', () {
    test('the hand chosen on two staves, the whole piece on one', () {
      final result = _result(hands: 'right');
      expect(RunCount.of(result, twoHands: true).part, _right);
      expect(RunCount.of(result, twoHands: false).isWhole, isTrue);
      expect(RunCount.of(_result(), twoHands: true).isWhole, isTrue);
    });

    test('a kit without one of its pieces', () {
      final run = RunCount.of(_result(), twoHands: false, muted: {'kick'});
      expect(run.isWhole, isFalse);
      expect(run.part!.muted, {'kick'});
    });

    test('the speed and the waiting', () {
      expect(RunCount.of(_result(), twoHands: true).masters(_steps), isTrue);
      RunCount of(SessionResult result) => RunCount.of(result, twoHands: true);
      expect(of(_result(speed: .75)).atSpeed, isFalse);
      expect(of(_result(speed: 1.25)).atSpeed, isTrue);
      expect(of(_result(wait: true)).withoutWait, isFalse);
    });
  });

  group('the places', () {
    test('a player from before gets the three latest under 60 %', () {
      final pieces = withFirstPlaces([
        _piece('a', best: 78),
        _piece('b', best: 20),
        _piece('c'),
        _piece('kit', instrument: AppInstrument.drums),
        _piece('d', best: 59),
        _piece('e', best: 10),
      ], _steps);
      expect(_held(pieces), ['b', 'c', 'kit', 'd']);
    });

    test('only the three latest stay when there are more', () {
      final pieces = [
        for (final id in ['a', 'b', 'c', 'd']) _piece(id, place: true),
      ];
      expect(_held(withPlacesOf(pieces, _steps, now: _now)), ['a', 'b', 'c']);
    });

    test('a piece known from elsewhere takes what is free, no more', () {
      final pieces = [
        _piece('new'),
        _piece('aside'),
        _piece('a', place: true),
        _piece('b', place: true),
        _piece('new2'),
      ];
      expect(
        _held(withPlacesOf(pieces, _steps, now: _now, added: {'new', 'new2'})),
        ['new', 'a', 'b'],
      );
    });

    test(
      'a place taken or left is dated, and later than the change before',
      () {
        final ahead = DateTime(2027);
        final pieces = [
          for (final id in ['a', 'b', 'c']) _piece(id, place: true),
          _piece('d', place: true).copyWith(placeChangedAt: ahead),
          _piece('aside'),
        ];
        final placed = withPlacesOf(pieces, _steps, now: _now);
        expect(placed.first.placeChangedAt, isNull, reason: 'nothing changed');
        expect(
          placed[3].placeChangedAt,
          ahead.add(const Duration(milliseconds: 1)),
        );
        expect(placed.last.placeSince, isNull);
        final taken = withPlacesOf(
          [_piece('x')],
          _steps,
          now: _now,
          added: {'x'},
        );
        expect(taken.single.placeChangedAt, _now);
      },
    );

    test('a swap is asked for a new piece when the three are taken', () {
      bool asked(List<PlayedPiece> pieces, String id) =>
          needsSwap(pieces, _entry(id), AppInstrument.keyboard, _steps);
      final full = [
        for (final id in ['a', 'b', 'c']) _piece(id, place: true),
        _piece('done', best: 78),
        _piece('aside', best: 35),
      ];
      expect(asked(full, 'new'), isTrue);
      expect(asked(full, 'aside'), isTrue);
      expect(asked(full, 'a'), isFalse);
      expect(asked(full, 'done'), isFalse);
      expect(asked(full.skip(1).toList(), 'new'), isFalse);
      expect(
        needsSwap(full, _entry('kit'), AppInstrument.drums, _steps),
        isFalse,
      );
    });
  });

  group('playing', () {
    var now = DateTime(2026, 12, 27, 10);

    ProviderContainer container(FakePreferencesService prefs) {
      final c = ProviderContainer(
        overrides: [
          preferencesServiceProvider.overrideWithValue(prefs),
          currentUserIdProvider.overrideWithValue(null),
          drumsEnabledProvider.overrideWithValue(true),
          nowFnProvider.overrideWithValue(
            () => now = now.add(const Duration(minutes: 1)),
          ),
        ],
      );
      addTearDown(c.dispose);
      c.listen(recentPiecesProvider, (_, _) {});
      return c;
    }

    Future<void> play(ProviderContainer c, String id) => c
        .read(recentPiecesProvider.notifier)
        .markPlayed(_entry(id), isPercussion: false);

    Future<List<PlayedPiece>> pieces(ProviderContainer c) =>
        c.read(recentPiecesProvider.future);

    test('fills the free places, then takes none without a choice', () async {
      final c = container(FakePreferencesService());
      for (final id in ['a', 'b', 'c', 'd']) {
        await play(c, id);
      }
      expect(_held(await pieces(c)), ['c', 'b', 'a']);
    });

    test('a chosen swap waits for the piece to be played', () async {
      final prefs = FakePreferencesService();
      final c = container(prefs);
      for (final id in ['a', 'b', 'c']) {
        await play(c, id);
      }
      await c
          .read(recentPiecesProvider.notifier)
          .recordRun(_entry('a'), isPercussion: false, run: _run(35));
      c.read(pendingSwapProvider.notifier).choose(leaving: 'a', arriving: 'd');
      expect(_held(await pieces(c)), ['a', 'c', 'b']);
      await play(c, 'd');
      expect(_held(await pieces(c)), ['d', 'c', 'b']);
      expect(c.read(pendingSwapProvider), isNull);

      // It comes back with its score and its tries.
      c.read(pendingSwapProvider.notifier).choose(leaving: 'b', arriving: 'a');
      await play(c, 'a');
      final back = (await pieces(c)).first;
      expect((back.entry.id, back.holdsPlace, back.best), ('a', true, 35));
      expect(back.tries, hasLength(1));
    });

    test('a freed piece never takes a place again', () async {
      final c = container(FakePreferencesService());
      await play(c, 'a');
      await c
          .read(recentPiecesProvider.notifier)
          .recordRun(_entry('a'), isPercussion: false, run: _run(64));
      await play(c, 'a');
      expect(_held(await pieces(c)), isEmpty);
    });

    test('everything survives a restart', () async {
      final prefs = FakePreferencesService();
      final c = container(prefs);
      final notifier = c.read(recentPiecesProvider.notifier);
      const RunPart kit = (hand: null, muted: {'kick'});
      await notifier.recordRun(
        _entry('a'),
        isPercussion: true,
        run: _run(85, part: kit),
      );
      await notifier.recordRun(_entry('a'), isPercussion: true, run: _run(92));
      final read = (await pieces(container(prefs))).single;
      expect(read.mastered, isTrue);
      expect(read.partBest!.part.muted, {'kick'});
      expect(read.partBest!.score, 85);
      expect(read.tryCount, 2);
      expect(read.tries.map((t) => (t.score, t.way)), [
        (85.0, PlayedWay.partOfKit),
        (92.0, PlayedWay.whole),
      ]);
      expect(read.tries.first.muted, {'kick'});
      expect(read.tries.first.id, isNull);
      expect(read.comparableTries, hasLength(2));
    });

    test(
      'the curve of part of the kit follows what its best score left out',
      () async {
        final c = container(FakePreferencesService());
        final notifier = c.read(recentPiecesProvider.notifier);
        for (final (score, muted) in [
          (62.0, {'kick'}),
          (70.0, {'snare'}),
          (85.0, {'kick'}),
          (42.0, <String>{}),
        ]) {
          await notifier.recordRun(
            _entry('a'),
            isPercussion: true,
            run: _run(
              score,
              part: muted.isEmpty ? null : (hand: null, muted: muted),
            ),
          );
        }
        final piece = (await pieces(c)).single;
        expect(piece.tryCount, 4);
        expect(piece.comparableTries.map((t) => t.score), [62, 85, 42]);
      },
    );

    test('a list from before the scores of each hand loses nothing', () async {
      final prefs = FakePreferencesService();
      await play(container(prefs), 'a');
      final key = recentPiecesKey(null);
      final list = jsonDecode((await prefs.getString(key))!) as List;
      (list.single as Map<String, dynamic>).addAll({
        'best': 64.0,
        'part': {'hand': 'left', 'score': 85.0},
        'tryCount': 3,
        'wholeTryCount': 1,
        'tries': [
          [DateTime(2026, 12, 1).millisecondsSinceEpoch, 64.0],
        ],
      });
      await prefs.setString(key, jsonEncode(list));
      final read = (await pieces(container(prefs))).single;
      expect(read.best, 64);
      expect(read.bestOf(PlayedWay.leftHand), 85);
      expect(read.tryCount, 3);
      expect(read.tries.single.way, PlayedWay.whole);
    });

    test('a list from before the places gets its first ones', () async {
      final prefs = FakePreferencesService();
      await play(container(prefs), 'a');
      final key = recentPiecesKey(null);
      await prefs.setString(
        key,
        prefs.store[key]!.replaceAll('"place":true', '"former":1'),
      );
      expect(_held(await pieces(container(prefs))), ['a']);
    });
  });

  group('what the end of a run says', () {
    RunStepKind? said(PlayedPiece? piece, RunCount run) =>
        runStepOf(piece, run, _steps)?.kind;
    final held = _piece('a', best: 45, place: true);

    test('a place freed, once', () {
      expect(said(held, _run(59.4)), isNull);
      expect(said(held, _run(59.5)), RunStepKind.placeFreed);
      expect(said(held, _run(63, atSpeed: false)), RunStepKind.placeFreed);
      expect(said(_piece('a', best: 63), _run(70)), isNull);
      expect(said(null, _run(70)), isNull);
      expect(runStepOf(held, _run(64), _steps)?.before, 45);
    });

    test('a piece mastered, once, whether or not it held a place', () {
      expect(said(held, _run(91)), RunStepKind.mastered);
      expect(said(_piece('a', best: 78), _run(91)), RunStepKind.mastered);
      expect(
        said(_piece('a', best: 91).copyWith(mastered: true), _run(95)),
        isNull,
      );
      // Too slow, or waited for: only the place is free.
      expect(said(held, _run(94, atSpeed: false)), RunStepKind.placeFreed);
      expect(said(held, _run(97, withoutWait: false)), RunStepKind.placeFreed);
    });

    test('a hand or a kit piece missing, while the place is taken', () {
      expect(said(held, _run(85, part: _right)), RunStepKind.partial);
      expect(said(held, _run(95, part: _right)), RunStepKind.partial);
      expect(said(held, _run(50, part: _right)), isNull);
      expect(said(_piece('a', best: 70), _run(85, part: _right)), isNull);
    });

    test('what a high score lacks to master the piece', () {
      expect(_run(95).missingToMaster, isNull);
      expect(_run(95, atSpeed: false).missingToMaster, 'speed');
      expect(_run(95, part: _right).missingToMaster, 'hands');
      expect(
        _run(95, part: (hand: null, muted: const {'kick'})).missingToMaster,
        'kit',
      );
      expect(_run(95, withoutWait: false).missingToMaster, 'wait');
    });
  });
}
