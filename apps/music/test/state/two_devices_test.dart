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

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:music/services/connectivity_service.dart';
import 'package:music/services/music_data_service.dart';
import 'package:music/services/play_sync_service.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/state/account_pieces.dart';
import 'package:music/state/instrument_context.dart';
import 'package:music/state/now_provider.dart';
import 'package:music/state/places_unsent.dart';
import 'package:music/state/practice_places.dart';
import 'package:music/state/recent_pieces.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/state/session_notifier.dart';
import 'package:music/state/sync_retry.dart';

import '../support/music_data_fakes.dart';
import '../support/prefs_fakes.dart';
import '../support/retry_fakes.dart';
import 'two_devices_test.mocks.dart';

CatalogEntry _entry(String id) => CatalogEntry(
  id: 'catalog-$id',
  title: id,
  composer: '',
  level: PracticeLevel.beginner,
  catalogId: id,
);

var _now = DateTime(2026, 12, 27, 10);

/// What the server keeps of an account, by the same rules.
class _Account {
  final runs = <String, List<(RunCount, DateTime)>>{};
  final places = <String, PlaceState>{};

  void set(PlaceChange change) {
    final former = places[change.scoreId];
    if (former != null && !change.changedAt.isAfter(former.changedAt)) return;
    places[change.scoreId] = (
      held: change.held,
      changedAt: change.changedAt,
      startedAt: change.startedAt ?? former?.startedAt,
    );
  }

  List<AccountPiece> get pieces => [
    for (final id in {...runs.keys, ...places.keys})
      AccountPiece(
        entry: _entry(id),
        playedAt: [
          for (final (_, at) in runs[id] ?? const <(RunCount, DateTime)>[]) at,
          if (places[id] case final place?) place.startedAt ?? place.changedAt,
        ].reduce((a, b) => a.isAfter(b) ? a : b),
        best: _best(id, (run) => run.isWhole),
        progress: AccountProgress(
          bestMastering: _best(
            id,
            (run) => run.isWhole && run.atSpeed && run.withoutWait,
          ),
          partBests: [
            for (final (run, _) in runs[id] ?? const <(RunCount, DateTime)>[])
              if (run.part case final part?) (part: part, score: run.score),
          ],
          runCount: runs[id]?.length ?? 0,
          tries: PlayedPiece.lastTries([
            for (final (run, at) in runs[id] ?? const <(RunCount, DateTime)>[])
              (
                at: at,
                score: run.score,
                way: run.way,
                muted: run.part?.muted ?? const {},
                id: run.id,
              ),
          ]),
          place: places[id],
        ),
      ),
  ];

  double? _best(String id, bool Function(RunCount) counts) => [
    for (final (run, _) in runs[id] ?? const <(RunCount, DateTime)>[])
      if (counts(run)) run.score,
  ].fold(null, (a, b) => a == null || b > a ? b : a);
}

class _Device {
  _Device(this.account) {
    final service = MockPlaySyncService();
    Future<T> whenOnline<T>(T Function() answer) async =>
        online ? answer() : throw Exception('offline');
    when(
      service.playedPieces(),
    ).thenAnswer((_) => whenOnline(() => account.pieces));
    when(service.setPlaces(any)).thenAnswer((call) {
      final changes = call.positionalArguments.single as List<PlaceChange>;
      return whenOnline(() => changes.forEach(account.set));
    });
    final connectivity = MockConnectivityService();
    when(connectivity.onOnline).thenAnswer((_) => _network.stream);
    when(connectivity.isDefinitelyOffline()).thenAnswer((_) async => !online);
    container = ProviderContainer(
      overrides: [
        preferencesServiceProvider.overrideWithValue(FakePreferencesService()),
        currentUserIdProvider.overrideWithValue('u1'),
        retrySchedulerFactoryProvider.overrideWithValue(HandRetryScheduler.new),
        nowFnProvider.overrideWithValue(() => _now),
        connectivityServiceProvider.overrideWithValue(connectivity),
        musicDataServiceProvider.overrideWithValue(FakeMusicDataService()),
        playSyncServiceProvider.overrideWithValue(service),
      ],
    );
    container.listen(recentPiecesProvider, (_, _) {});
    addTearDown(container.dispose);
    addTearDown(_network.close);
  }

  final _Account account;
  final _network = StreamController<void>.broadcast();
  final _unsent = <(String, RunCount, DateTime)>[];
  late final ProviderContainer container;
  bool online = true;
  static var _ids = 0;

  RecentPieces get _notifier => container.read(recentPiecesProvider.notifier);

  Future<void> play(
    String id,
    double score, {
    RunPart? part,
    bool atSpeed = true,
  }) async {
    _now = _now.add(const Duration(minutes: 1));
    final run = RunCount(
      score: score,
      part: part,
      atSpeed: atSpeed,
      withoutWait: true,
      id: 'run-${_ids++}',
    );
    await _notifier.markPlayed(_entry(id), isPercussion: false);
    await _notifier.recordRun(_entry(id), isPercussion: false, run: run);
    _unsent.add((id, run, _now));
    if (online) _send();
    await pumpEventQueue();
  }

  Future<void> swap(String leaving, String arriving) async {
    _now = _now.add(const Duration(minutes: 1));
    await _notifier.swap(
      leaving: _entry(leaving).id,
      arriving: _entry(arriving),
      isPercussion: false,
    );
    await pumpEventQueue();
  }

  void _send() {
    for (final (id, run, at) in _unsent) {
      account.runs.putIfAbsent(id, () => []).add((run, at));
    }
    _unsent.clear();
  }

  /// The network is back. The pieces may be asked for before the runs are sent.
  Future<void> connect({bool runsFirst = true}) async {
    online = true;
    if (runsFirst) _send();
    _network.add(null);
    await pumpEventQueue();
    _send();
  }

  Future<List<PlayedPiece>> get pieces =>
      container.read(recentPiecesProvider.future);

  Future<PlayedPiece> piece(String id) async =>
      (await pieces).singleWhere((p) => p.entry.title == id);

  Future<Set<String>> get held async => {
    for (final p in await pieces)
      if (p.holdsPlace) p.entry.title,
  };
}

@GenerateNiceMocks([
  MockSpec<ConnectivityService>(),
  MockSpec<PlaySyncService>(),
])
void main() {
  late _Account account;
  late _Device phone;
  late _Device tablet;

  setUp(() {
    _now = DateTime(2026, 12, 27, 10);
    account = _Account();
    phone = _Device(account);
    tablet = _Device(account);
  });

  test(
    'two devices offline: the three latest on both, no score lost',
    () async {
      await phone.pieces;
      await tablet.pieces;
      phone.online = tablet.online = false;
      for (final (i, id) in ['a', 'b', 'c'].indexed) {
        await phone.play(id, 20.0 + i);
      }
      for (final (i, id) in ['d', 'e', 'f'].indexed) {
        await tablet.play(id, 40.0 + i);
      }
      await phone.play('c', 30);

      await phone.connect();
      await tablet.connect();
      await phone.connect();

      expect(await tablet.held, {'c', 'e', 'f'});
      expect(await phone.held, {'c', 'e', 'f'});
      for (final device in [phone, tablet]) {
        expect(
          {for (final p in await device.pieces) p.entry.title: p.best},
          {'a': 20, 'b': 21, 'c': 30, 'd': 40, 'e': 41, 'f': 42},
        );
        expect((await device.piece('c')).tryCount, 2);
      }
      expect(
        {
          for (final MapEntry(:key, :value) in account.places.entries)
            if (value.held) key,
        },
        {'c', 'e', 'f'},
      );
    },
  );

  test('a run is counted once, whichever arrives first', () async {
    await phone.pieces;
    await phone.play('a', 40);
    phone.online = false;
    await phone.play('a', 50, part: (hand: 'right', muted: const {}));
    await phone.connect(runsFirst: false);
    expect((await phone.piece('a')).tryCount, 2);
    await phone.connect();
    await phone.connect();
    final piece = await phone.piece('a');
    expect(piece.tryCount, 2);
    expect([for (final t in piece.tries) t.score], [40, 50]);
    expect(piece.bestOf(PlayedWay.rightHand), 50);
  });

  test('beyond the last twenty, the count is still that of all', () async {
    await phone.pieces;
    for (var i = 0; i < 15; i++) {
      await phone.play('a', 10.0 + i);
    }
    await tablet.connect();
    for (var i = 0; i < 12; i++) {
      await tablet.play('a', 30.0 + i);
    }
    await phone.connect();
    for (final device in [phone, tablet]) {
      final piece = await device.piece('a');
      expect(piece.tryCount, 27);
      expect(piece.tries, hasLength(20));
      expect(piece.tries.last.score, 41);
    }
  });

  test('a swap made on one device is seen on the other', () async {
    for (final id in ['a', 'b', 'c']) {
      await phone.play(id, 40);
    }
    await tablet.connect();
    expect(await tablet.held, {'a', 'b', 'c'});

    await phone.swap('b', 'd');
    await tablet.connect();
    expect(await tablet.held, {'a', 'c', 'd'});
    expect((await tablet.piece('d')).onlyChosen, isTrue);
    expect((await tablet.piece('b')).best, 40);

    await tablet.play('d', 25);
    await phone.connect();
    final chosen = await phone.piece('d');
    expect(chosen.onlyChosen, isFalse);
    expect(chosen.best, 25);
  });

  test('a swap the server did not get is known, until it has it', () async {
    await phone.play('a', 40);
    phone.online = false;
    await phone.swap('a', 'd');
    expect(phone.container.read(placesUnsentProvider), isTrue);
    await phone.connect();
    expect(phone.container.read(placesUnsentProvider), isFalse);
  });

  test('a piece set aside does not come back on a new device', () async {
    for (final id in ['a', 'b', 'c']) {
      await phone.play(id, 40);
    }
    await phone.swap('a', 'd');
    await phone.play('d', 70);
    expect(await phone.held, {'b', 'c'});
    await tablet.connect();
    expect(await tablet.held, {'b', 'c'}, reason: 'one place is free');
    expect((await tablet.piece('a')).placeSince, isNotNull);
  });

  test(
    'mastered on one device is mastered on both, a slow run is not',
    () async {
      await phone.play('a', 94, atSpeed: false);
      await phone.play('b', 92);
      await tablet.connect();
      expect((await tablet.piece('a')).mastered, isFalse);
      expect((await tablet.piece('b')).mastered, isTrue);
      expect(await tablet.held, isEmpty);
    },
  );

  test('a run kept without an id is not counted twice', () async {
    const steps = (free: 60, mastered: 90);
    final at = DateTime(2026, 12, 20);
    PieceTry one(double score, String? id, [PlayedWay way = PlayedWay.whole]) =>
        (at: at, score: score, way: way, muted: const {}, id: id);
    final device = PlayedPiece(
      entry: _entry('a'),
      instrument: AppInstrument.keyboard,
      playedAt: at,
      tryCount: 3,
      tries: [
        one(72.31, null),
        one(50, null, PlayedWay.partOfKit),
        one(72.31, null, PlayedWay.rightHand),
      ],
    );
    List<PlayedPiece> merge(List<PlayedPiece> pieces) =>
        mergePlayedPieces(pieces, [
          AccountPiece(
            entry: _entry('a'),
            playedAt: at,
            progress: AccountProgress(
              runCount: 2,
              tries: [
                one(72.30999755859375, 's1'),
                one(72.30999755859375, 's2', PlayedWay.rightHand),
              ],
            ),
          ),
        ], steps);
    final merged = merge(merge([device])).single;
    expect(merged.tryCount, 3);
    expect(merged.tries, hasLength(3));
  });
}
