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
import 'package:music/services/music_local_data.dart';
import 'package:music/services/play_sync_service.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/state/account_pieces.dart';
import 'package:music/state/catalog_names.dart';
import 'package:music/state/drums_access.dart';
import 'package:music/state/instrument_context.dart';
import 'package:music/state/music_data_epoch.dart';
import 'package:music/state/music_data_erasure.dart';
import 'package:music/state/now_provider.dart';
import 'package:music/state/practice_places.dart';
import 'package:music/state/recent_pieces.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/state/session_notifier.dart';
import 'package:music/state/sync_retry.dart';

import '../support/prefs_fakes.dart';
import '../support/retry_fakes.dart';
import 'recent_pieces_test.mocks.dart';

final _user = StateProvider<String?>((_) => 'u1');

CatalogEntry _piece(String id) => CatalogEntry(
  id: 'catalog-$id',
  title: id,
  composer: 'Composer',
  level: PracticeLevel.intermediate,
  localizedNames: const {'fr': LocalizedName(title: 'Nom')},
  catalogId: id,
  instrument: ScoreInstrument.keyboard,
);

RunCount _run(double score, {bool whole = true}) => RunCount(
  score: score,
  part: whole ? null : (hand: 'right', muted: const {}),
  atSpeed: true,
  withoutWait: true,
);

AccountPiece _known(
  String id, {
  required DateTime at,
  double? best,
  String? otherId,
}) =>
    AccountPiece(entry: _piece(id), otherId: otherId, playedAt: at, best: best);

class _FailingPreferences extends FakePreferencesService {
  bool broken = false;

  @override
  Future<void> setString(String key, String value) async {
    if (broken) throw Exception('storage full');
    await super.setString(key, value);
  }
}

@GenerateNiceMocks([
  MockSpec<ConnectivityService>(),
  MockSpec<MusicDataService>(),
  MockSpec<MusicLocalData>(),
  MockSpec<PlaySyncService>(),
])
void main() {
  late FakePreferencesService prefs;
  late MockPlaySyncService server;
  late MockMusicDataService data;
  late MockMusicLocalData device;
  late StreamController<void> online;
  late HandRetryScheduler retry;
  var offline = false;
  var now = DateTime(2026, 12, 27, 10);

  ProviderContainer container() {
    final connectivity = MockConnectivityService();
    when(connectivity.onOnline).thenAnswer((_) => online.stream);
    when(connectivity.isDefinitelyOffline()).thenAnswer((_) async => offline);
    final c = ProviderContainer(
      overrides: [
        preferencesServiceProvider.overrideWithValue(prefs),
        currentUserIdProvider.overrideWith((ref) => ref.watch(_user)),
        nowFnProvider.overrideWithValue(() => now),
        drumsEnabledProvider.overrideWithValue(true),
        connectivityServiceProvider.overrideWithValue(connectivity),
        musicDataServiceProvider.overrideWithValue(data),
        musicLocalDataProvider.overrideWithValue(device),
        playSyncServiceProvider.overrideWithValue(server),
        retrySchedulerFactoryProvider.overrideWithValue(() => retry),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  setUp(() {
    prefs = FakePreferencesService();
    server = MockPlaySyncService();
    retry = HandRetryScheduler();
    data = MockMusicDataService();
    device = MockMusicLocalData();
    online = StreamController<void>.broadcast();
    addTearDown(online.close);
    offline = false;
    when(server.playedPieces()).thenAnswer((_) async => const []);
    when(data.erasedAt()).thenAnswer((_) async => 0);
    when(data.eraseMyData()).thenAnswer((_) async => 5000);
    when(device.erase(any)).thenAnswer((call) async {
      final userId = call.positionalArguments.single as String;
      await prefs.remove(recentPiecesKey(userId));
    });
  });

  Future<List<PlayedPiece>> pieces(ProviderContainer c) =>
      c.read(recentPiecesProvider.future);

  test('a started piece is first and has no score yet', () async {
    final c = container();
    final notifier = c.read(recentPiecesProvider.notifier);
    await notifier.markPlayed(_piece('a'), isPercussion: false);
    now = now.add(const Duration(hours: 1));
    await notifier.markPlayed(_piece('b'), isPercussion: false);

    expect([for (final p in await pieces(c)) p.entry.title], ['b', 'a']);
    expect((await pieces(c)).first.best, isNull);
    expect((await pieces(c)).first.playedAt, now);
  });

  test('the best score stays, a start and its score both count', () async {
    final c = container();
    final notifier = c.read(recentPiecesProvider.notifier);
    Future<void> run(double score, {bool whole = true}) => Future.wait([
      notifier.markPlayed(_piece('a'), isPercussion: false),
      notifier.recordRun(
        _piece('a'),
        isPercussion: false,
        run: _run(score, whole: whole),
      ),
    ]);
    await run(45);
    await run(30);
    expect((await pieces(c)).single.best, 45);
    await run(95, whole: false);
    expect((await pieces(c)).single.best, 45, reason: 'one hand only');
    await run(52);
    expect((await pieces(c)).single.best, 52);
  });

  group('a swap', () {
    Future<List<String>> held(ProviderContainer c) async => [
      for (final p in await pieces(c))
        if (p.holdsPlace) p.entry.title,
    ];

    test('sets a piece aside with its score, for one never played', () async {
      final c = container();
      final notifier = c.read(recentPiecesProvider.notifier);
      for (final id in ['a', 'b', 'c']) {
        await notifier.recordRun(
          _piece(id),
          isPercussion: false,
          run: _run(40),
        );
      }
      await notifier.swap(
        leaving: _piece('b').id,
        arriving: _piece('d'),
        isPercussion: false,
      );
      expect(await held(c), unorderedEquals(['a', 'c', 'd']));
      final all = await pieces(c);
      expect(all.singleWhere((p) => p.entry.title == 'b').best, 40);
      final chosen = all.singleWhere((p) => p.entry.title == 'd');
      expect(chosen.onlyChosen, isTrue);
      expect(chosen.tryCount, 0);

      // The choice survives a restart, and a first start makes it played.
      final again = container();
      expect(await held(again), unorderedEquals(['a', 'c', 'd']));
      await again
          .read(recentPiecesProvider.notifier)
          .markPlayed(_piece('d'), isPercussion: false);
      expect(
        (await pieces(
          again,
        )).singleWhere((p) => p.entry.title == 'd').onlyChosen,
        isFalse,
      );
      expect(await held(again), unorderedEquals(['a', 'c', 'd']));
    });

    test('brings back a piece set aside, as it was', () async {
      final c = container();
      final notifier = c.read(recentPiecesProvider.notifier);
      for (final id in ['a', 'b', 'c']) {
        await notifier.recordRun(
          _piece(id),
          isPercussion: false,
          run: _run(40),
        );
      }
      Future<void> swap(String leaving, String arriving) => notifier.swap(
        leaving: _piece(leaving).id,
        arriving: _piece(arriving),
        isPercussion: false,
      );
      await swap('b', 'd');
      await swap('d', 'b');
      expect(await held(c), unorderedEquals(['a', 'b', 'c']));
      final back = (await pieces(c)).singleWhere((p) => p.entry.title == 'b');
      expect(back.best, 40);
      expect(back.onlyChosen, isFalse);
    });
  });

  test('a piece has just freed its place on its first good run only', () async {
    const steps = (free: 60, mastered: 90);
    final c = container();
    final notifier = c.read(recentPiecesProvider.notifier);
    Future<bool> after(double score) async {
      await notifier.recordRun(
        _piece('a'),
        isPercussion: false,
        run: _run(score),
      );
      return (await pieces(c)).single.justFreed(steps);
    }

    expect(await after(45), isFalse);
    expect(await after(62), isTrue);
    expect(await after(70), isFalse);
  });

  test('best scores are given by piece, without the unfinished ones', () async {
    final c = container();
    c.listen(bestScoresProvider, (_, _) {});
    final notifier = c.read(recentPiecesProvider.notifier);
    await notifier.markPlayed(_piece('a'), isPercussion: false);
    await notifier.recordRun(_piece('b'), isPercussion: false, run: _run(44.6));
    expect(c.read(bestScoresProvider), {'catalog-b': 45});
  });

  test('the list survives a restart, with its names', () async {
    await container()
        .read(recentPiecesProvider.notifier)
        .recordRun(_piece('a'), isPercussion: false, run: _run(78));
    final read = (await pieces(container())).single;
    expect(read.best, 78);
    expect(read.entry.catalogId, 'a');
    expect(read.entry.titleIn('fr'), 'Nom');
    expect(read.entry.instrument, ScoreInstrument.keyboard);
  });

  test('nothing passes from an account to a guest', () async {
    final c = container();
    await c
        .read(recentPiecesProvider.notifier)
        .markPlayed(_piece('a'), isPercussion: false);
    c.read(_user.notifier).state = null;
    expect(await pieces(c), isEmpty);
    c.read(_user.notifier).state = 'u1';
    expect(await pieces(c), hasLength(1));
  });

  test(
    'an erasure empties the list, and a run in progress does not refill it',
    () async {
      final c = container();
      c.listen(recentPiecesProvider, (_, _) {});
      final notifier = c.read(recentPiecesProvider.notifier);
      await notifier.markPlayed(_piece('a'), isPercussion: false);

      // The storage goes first, the epoch last: a run ends in between.
      await prefs.remove(recentPiecesKey('u1'));
      await notifier.markPlayed(_piece('b'), isPercussion: false);
      c.read(musicDataEpochProvider.notifier).bump();

      expect([for (final p in await pieces(c)) p.entry.title], ['b']);
    },
  );

  test('a storage failure loses one piece, not the next ones', () async {
    final failing = _FailingPreferences();
    prefs = failing;
    final c = container();
    c.listen(recentPiecesProvider, (_, _) {});
    final notifier = c.read(recentPiecesProvider.notifier);
    failing.broken = true;
    await notifier.markPlayed(_piece('a'), isPercussion: false);
    failing.broken = false;
    await notifier.markPlayed(_piece('b'), isPercussion: false);

    expect([for (final p in await pieces(c)) p.entry.title], ['b']);
    expect(failing.store[recentPiecesKey('u1')], contains('catalog-b'));
  });

  test('each instrument has its own pieces', () async {
    final c = container();
    c.listen(recentPiecesOfInstrumentProvider, (_, _) {});
    final notifier = c.read(recentPiecesProvider.notifier);
    await notifier.markPlayed(_piece('piano'), isPercussion: false);
    await notifier.markPlayed(_piece('kit'), isPercussion: true);
    Future<List<String>> shown() async => [
      for (final p in await c.read(recentPiecesOfInstrumentProvider.future))
        p.entry.title,
    ];
    expect(await shown(), ['piano']);
    c.read(instrumentContextProvider.notifier).select(AppInstrument.drums);
    expect(await shown(), ['kit']);
  });

  test('a piece that the app shipped before is no longer listed', () async {
    final c = container();
    await c
        .read(recentPiecesProvider.notifier)
        .recordRun(
          const CatalogEntry(
            id: 'twinkle',
            title: 'Twinkle, Twinkle, Little Star',
            composer: 'Traditional',
            assetPath: 'assets/scores/beginner/twinkle.musicxml',
            level: PracticeLevel.beginner,
          ),
          isPercussion: false,
          run: const RunCount(score: 80, atSpeed: true, withoutWait: true),
        );
    expect(await pieces(container()), isEmpty);
  });

  test('an unreadable list counts as none, and nothing is dropped', () async {
    prefs = FakePreferencesService();
    await prefs.setString(recentPiecesKey('u1'), '{broken');
    final c = container();
    expect(await pieces(c), isEmpty);
    final notifier = c.read(recentPiecesProvider.notifier);
    for (var i = 0; i <= 200; i++) {
      await notifier.markPlayed(_piece('$i'), isPercussion: false);
    }
    expect(await pieces(c), hasLength(201));
  });

  group('the pieces of the account', () {
    final lastWeek = DateTime(2026, 12, 20);
    final today = DateTime(2026, 12, 27, 9);

    /// The device holds `a`, at 50, played today.
    Future<void> playedHere() async {
      now = today;
      await container()
          .read(recentPiecesProvider.notifier)
          .recordRun(_piece('a'), isPercussion: false, run: _run(50));
    }

    /// The answer of the server, given by hand.
    Completer<List<AccountPiece>> answerLater() {
      final answer = Completer<List<AccountPiece>>();
      when(server.playedPieces()).thenAnswer((_) => answer.future);
      return answer;
    }

    void answer(List<AccountPiece> pieces) =>
        when(server.playedPieces()).thenAnswer((_) async => pieces);

    List<String> titles(List<PlayedPiece> pieces) => [
      for (final p in pieces) p.entry.title,
    ];

    test('are the first list of a device that knows none', () async {
      answer([_known('a', at: today, best: 72), _known('b', at: lastWeek)]);
      final c = container();
      final states = <AsyncValue<List<PlayedPiece>>>[];
      c.listen(recentPiecesProvider, (_, s) => states.add(s));
      expect(titles(await pieces(c)), ['a', 'b']);
      await pumpEventQueue();
      expect(
        states.where((s) => s.valueOrNull?.isEmpty ?? false),
        isEmpty,
        reason: 'never an empty list first',
      );
      expect(titles(await pieces(container())), ['a', 'b'], reason: 'kept');
    });

    test('join those of the device: highest best, latest date', () async {
      await playedHere();
      answer([
        _known('b', at: today.add(const Duration(minutes: 1)), best: 30),
        _known('a', at: lastWeek, best: 70),
      ]);
      final c = container();
      c.listen(bestScoresProvider, (_, _) {});
      expect(titles(await pieces(c)), ['a'], reason: 'the device at once');
      await pumpEventQueue();
      final joined = await pieces(c);
      expect(titles(joined), ['b', 'a']);
      expect(joined.last.playedAt, today);
      expect(c.read(bestScoresProvider), {'catalog-a': 70, 'catalog-b': 30});
    });

    test('bring the first notes a kept piece lacks, and keep them', () async {
      const notes = '1 P 0 4/4 G5x/8 & F4/4';
      CatalogEntry entry([String? opening]) => CatalogEntry(
        id: 'catalog-a',
        title: 'a',
        composer: '',
        level: PracticeLevel.beginner,
        catalogId: 'a',
        openingNotes: opening,
        timeSig: opening == null ? null : '4/4',
      );
      Future<CatalogEntry> shown(ProviderContainer c) async {
        await pieces(c);
        await pumpEventQueue();
        return (await pieces(c)).single.entry;
      }

      void known(String? opening) => when(server.playedPieces()).thenAnswer(
        (_) async => [AccountPiece(entry: entry(opening), playedAt: now)],
      );

      known(null);
      final before = container()..read(_user.notifier).state = 'u1';
      await before
          .read(recentPiecesProvider.notifier)
          .markPlayed(entry(), isPercussion: true);
      expect((await shown(before)).openingNotes, isNull);

      known(notes);
      final after = container()..read(_user.notifier).state = 'u1';
      expect((await shown(after)).openingNotes, notes);
      expect((await shown(after)).timeSig, '4/4');

      known(null);
      final later = container()..read(_user.notifier).state = 'u1';
      expect((await shown(later)).openingNotes, notes);
    });

    test('never lower a best, nor lose a piece not sent yet', () async {
      await playedHere();
      answer([_known('b', at: lastWeek)]);
      final c = container();
      await pieces(c);
      await pumpEventQueue();
      expect(titles(await pieces(c)), ['a', 'b']);
      answer([_known('a', at: lastWeek, best: 20)]);
      online.add(null);
      await pumpEventQueue();
      expect((await pieces(c)).first.best, 50);
    });

    test('are one piece under the two ids of an accepted score', () async {
      const mine = CatalogEntry(
        id: 'contrib-x',
        title: 'mine',
        composer: '',
        level: PracticeLevel.beginner,
        contributedId: 'x',
      );
      Future<void> play(ProviderContainer c, CatalogEntry entry, double score) {
        return c
            .read(recentPiecesProvider.notifier)
            .recordRun(entry, isPercussion: false, run: _run(score));
      }

      await play(container(), mine, 80);
      answer([_known('a', at: lastWeek, best: 60, otherId: 'contrib-x')]);
      final c = container();
      c.listen(bestScoresProvider, (_, _) {});
      await pieces(c);
      await pumpEventQueue();
      expect((await pieces(c)).single.entry, mine);
      expect(c.read(bestScoresProvider), {'contrib-x': 80, 'catalog-a': 80});

      // Opened from the catalogue since: still one, and still known by both.
      await play(c, _piece('a'), 90);
      expect((await pieces(c)).single.entry, _piece('a'));
      expect(c.read(bestScoresProvider), {'contrib-x': 90, 'catalog-a': 90});
      expect((await pieces(container())).single.otherIds, {'contrib-x'});
    });

    test('a drum piece goes to the drums', () async {
      answer([
        AccountPiece(
          entry: includedPiece('01a2ccfe-1540-77c1-b1bd-c03f2c72a4e6')!,
          playedAt: today,
        ),
      ]);
      expect(
        (await pieces(container())).single.instrument,
        AppInstrument.drums,
      );
    });

    test('all stay, however many', () async {
      await playedHere();
      answer([
        for (var i = 0; i < 250; i++)
          _known('$i', at: lastWeek.subtract(Duration(minutes: i))),
      ]);
      final c = container();
      await pieces(c);
      await pumpEventQueue();
      final kept = await pieces(c);
      expect(kept, hasLength(251));
      expect(kept.first.entry.title, 'a');
    });

    test('without an answer the device goes on alone', () async {
      await playedHere();
      when(server.playedPieces()).thenThrow(Exception('unimplemented'));
      final c = container();
      await pieces(c);
      await pumpEventQueue();
      expect(c.read(recentPiecesProvider), isA<AsyncData<List<PlayedPiece>>>());
      expect(titles(await pieces(c)), ['a']);
    });

    test('are asked again until they are read and the places sent', () async {
      when(server.playedPieces()).thenThrow(Exception('offline'));
      when(server.setPlaces(any)).thenThrow(Exception('offline'));
      final c = container();
      await c
          .read(recentPiecesProvider.notifier)
          .markPlayed(_piece('a'), isPercussion: false);
      await pumpEventQueue();
      expect(retry.pending, isNotNull);

      when(
        server.playedPieces(),
      ).thenAnswer((_) async => [_known('z', at: DateTime(2026, 12, 2))]);
      await retry.elapse();
      expect([for (final p in await pieces(c)) p.entry.title], ['a', 'z']);
      expect(retry.pending, isNotNull, reason: 'the places are not sent');

      clearInteractions(server);
      when(server.setPlaces(any)).thenAnswer((_) async {});
      await retry.elapse();
      verify(server.setPlaces(any)).called(1);
      expect(retry.pending, isNull);
    });

    test('the return of the network asks again', () async {
      when(server.playedPieces()).thenThrow(Exception('offline'));
      final c = container();
      expect(await pieces(c), isEmpty);
      answer([_known('a', at: today)]);
      online.add(null);
      await pumpEventQueue();
      expect(titles(await pieces(c)), ['a']);
    });

    testWidgets('the first answer is waited for two seconds', (tester) async {
      final late = answerLater();
      final c = container();
      c.listen(recentPiecesProvider, (_, _) {});
      await tester.pump(const Duration(milliseconds: 1900));
      expect(c.read(recentPiecesProvider).hasValue, isFalse);
      await tester.pump(const Duration(milliseconds: 200));
      expect(c.read(recentPiecesProvider).value, isEmpty);
      late.complete([_known('a', at: today)]);
      await tester.pump();
      await tester.pump();
      expect(titles(c.read(recentPiecesProvider).value!), ['a']);
    });

    testWidgets('no wait offline, nor for a guest', (tester) async {
      answerLater();
      offline = true;
      final c = container();
      c.listen(recentPiecesProvider, (_, _) {});
      await tester.pump();
      expect(c.read(recentPiecesProvider).value, isEmpty);

      offline = false;
      clearInteractions(server);
      final guest = container()..read(_user.notifier).state = null;
      guest.listen(recentPiecesProvider, (_, _) {});
      await tester.pump();
      expect(guest.read(recentPiecesProvider).value, isEmpty);
      verifyNever(server.playedPieces());
    });

    test('never go to another account, nor a guest piece to one', () async {
      final late = answerLater();
      final c = container();
      c.listen(recentPiecesProvider, (_, _) {});
      await pumpEventQueue();
      c.read(_user.notifier).state = null;
      await c
          .read(recentPiecesProvider.notifier)
          .markPlayed(_piece('guest'), isPercussion: false);
      late.complete([_known('a', at: today)]);
      await pumpEventQueue();
      expect(titles(await pieces(c)), ['guest']);
      expect(prefs.store[recentPiecesKey('u1')], isNull);

      answer([_known('b', at: today)]);
      c.read(_user.notifier).state = 'u2';
      expect(titles(await pieces(c)), ['b']);
      expect(c.read(bestScoresProvider), isEmpty);
    });

    group('after an erasure', () {
      test('an answer asked before does not come back', () async {
        await playedHere();
        final late = answerLater();
        final c = container();
        await pieces(c);
        await pumpEventQueue();
        answer(const []);
        await c.read(musicDataErasureProvider.notifier).erase();
        late.complete([_known('a', at: today)]);
        await pumpEventQueue();
        expect(await pieces(c), isEmpty);
        expect(prefs.store[recentPiecesKey('u1')], isNull);
      });

      test('nor one that arrives while the device is emptied', () async {
        await playedHere();
        final late = answerLater();
        final c = container();
        await pieces(c);
        await pumpEventQueue();
        answer(const []);
        when(device.erase(any)).thenAnswer((_) async {
          await prefs.remove(recentPiecesKey('u1'));
          late.complete([_known('a', at: today)]);
          await pumpEventQueue();
        });
        await c.read(musicDataErasureProvider.notifier).erase();
        await pumpEventQueue();
        expect(await pieces(c), isEmpty);
        expect(prefs.store[recentPiecesKey('u1')], isNull);
      });

      test('done on another device, this one is emptied too', () async {
        await playedHere();
        when(data.erasedAt()).thenAnswer((_) async => 9000);
        final c = container();
        c.listen(recentPiecesProvider, (_, _) {});
        await pumpEventQueue();
        expect(await pieces(c), isEmpty);
        expect(await pieces(container()), isEmpty);
      });
    });
  });
}
