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
import 'package:music/services/preferences_service.dart';
import 'package:music/state/catalog_names.dart';
import 'package:music/state/drums_access.dart';
import 'package:music/state/instrument_context.dart';
import 'package:music/state/music_data_epoch.dart';
import 'package:music/state/now_provider.dart';
import 'package:music/state/recent_pieces.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/state/session_notifier.dart';

import '../support/prefs_fakes.dart';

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

class _FailingPreferences extends FakePreferencesService {
  bool broken = false;

  @override
  Future<void> setString(String key, String value) async {
    if (broken) throw Exception('storage full');
    await super.setString(key, value);
  }
}

void main() {
  late FakePreferencesService prefs;
  var now = DateTime(2026, 12, 27, 10);

  ProviderContainer container() {
    final c = ProviderContainer(
      overrides: [
        preferencesServiceProvider.overrideWithValue(prefs),
        currentUserIdProvider.overrideWith((ref) => ref.watch(_user)),
        nowFnProvider.overrideWithValue(() => now),
        drumsEnabledProvider.overrideWithValue(true),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  setUp(() => prefs = FakePreferencesService());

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
      notifier.recordScore(
        _piece('a'),
        isPercussion: false,
        score: score,
        wholePiece: whole,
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

  test('best scores are given by piece, without the unfinished ones', () async {
    final c = container();
    c.listen(bestScoresProvider, (_, _) {});
    final notifier = c.read(recentPiecesProvider.notifier);
    await notifier.markPlayed(_piece('a'), isPercussion: false);
    await notifier.recordScore(
      _piece('b'),
      isPercussion: false,
      score: 44.6,
      wholePiece: true,
    );
    expect(c.read(bestScoresProvider), {'catalog-b': 45});
  });

  test('the list survives a restart, with its names', () async {
    await container()
        .read(recentPiecesProvider.notifier)
        .recordScore(
          _piece('a'),
          isPercussion: false,
          score: 78,
          wholePiece: true,
        );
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

  test('an unreadable list counts as none, and the list is bounded', () async {
    prefs = FakePreferencesService();
    await prefs.setString(recentPiecesKey('u1'), '{broken');
    final c = container();
    expect(await pieces(c), isEmpty);
    final notifier = c.read(recentPiecesProvider.notifier);
    for (var i = 0; i <= RecentPieces.limit; i++) {
      await notifier.markPlayed(_piece('$i'), isPercussion: false);
    }
    expect(await pieces(c), hasLength(RecentPieces.limit));
  });
}
