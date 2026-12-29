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

import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:music/services/catalog_service.dart';
import 'package:music/services/platform_info.dart';
import 'package:music/state/best_score.dart';
import 'package:music/state/player_data.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/widgets/live_score.dart';

import '../support/notation_fakes.dart';
import '../support/player_harness.dart';
import 'player_early_exit_test.mocks.dart';

const _published = CatalogEntry(
  id: 'sample',
  title: 'Sample Piece',
  composer: 'Tester',
  assetPath: 'assets/scores/beginner/sample.musicxml',
  level: PracticeLevel.beginner,
  catalogId: 'published',
);

void main() {
  final ready = find.byKey(const Key('opening-ready'));
  final unplugged = find.byKey(const Key('opening-unplugged'));

  testWidgets('names the note awaited, which starts the piece', (t) async {
    final h = PlayerHarness(t);
    await h.open();
    expect(ready, findsOneWidget);
    expect(find.textContaining(RegExp(r'^Play .+ to start$')), findsOneWidget);
    expect(find.textContaining('best score'), findsNothing);
    expect(find.textContaining('play button'), findsOneWidget);

    for (final key in h.data.expectedKeys) {
      h.player.noteOn(key);
    }
    await h.settle(2);
    expect(h.data.isPlaying, isTrue);
    expect(ready, findsNothing);
    await h.close();
  });

  testWidgets('the play button starts it too, after 3, 2, 1', (t) async {
    final h = PlayerHarness(t);
    await h.open();
    h.player
      ..toggleWaitMode()
      ..startPlayback();
    await h.settle(2);
    expect(ready, findsNothing);
    expect(h.data.countdownMs, greaterThan(0));
    final score = find.descendant(
      of: find.byType(LiveScore),
      matching: find.byType(Text),
    );
    expect(score, findsNothing, reason: 'nothing was judged yet');
    h.player.advance(h.data.countdownMs + 1);
    await h.settle(2);
    expect(score, findsWidgets);
    await h.close();
  });

  testWidgets('shows the best score of a published piece', (t) async {
    final catalog = MockCatalogService();
    when(
      catalog.fetchScoreBytes(any, ifNoneMatch: anyNamed('ifNoneMatch')),
    ).thenAnswer(
      (_) async =>
          ScoreBytesResult(data: Uint8List(1), etag: 'e', unchanged: false),
    );
    final h = PlayerHarness(t);
    await h.open(
      piece: _published,

      overrides: [
        catalogServiceProvider.overrideWithValue(catalog),
        bestScoreProvider('published').overrideWith((_) async => 45),
      ],
    );
    expect(find.text('Your best score: 45%'), findsOneWidget);
    expect(find.textContaining('play button'), findsNothing);
    await h.close();
  });

  testWidgets('drums: the pieces struck together, and the settings', (t) async {
    final h = PlayerHarness(t);
    await h.open(document: sampleDrumDocument(), port: 'Drum kit');
    expect(find.text('Strike to start'), findsOneWidget);
    await h.tap('opening-settings');
    expect(find.byKey(const Key('play-settings-done')), findsOneWidget);
    await h.close();
  });

  // The message goes away with the panel's arrival: coming back must not
  // depend on it.
  for (final (instrument, document) in [
    ('piano', null),
    ('drums', sampleDrumDocument()),
  ]) {
    testWidgets('$instrument: a look at the settings leaves the piece ready', (
      t,
    ) async {
      final h = PlayerHarness(t);
      await h.open(document: document);
      await h.tap('opening-settings');
      expect(ready, findsNothing);
      await h.tap('play-settings-done');
      expect(ready, findsOneWidget);

      for (final key in h.data.expectedKeys) {
        h.player.noteOn(key);
      }
      await h.settle(2);
      expect(h.data.isPlaying, isTrue);
      await h.close();
    });
  }

  testWidgets('without an instrument: play on the screen', (t) async {
    final h = PlayerHarness(t);
    await h.open(port: null);
    expect(unplugged, findsOneWidget);
    h.player
      ..setMode(RenderMode.partition)
      ..setKeyboardVisible(false);
    await h.settle();
    await h.tap('opening-on-screen');
    // The full score has no keyboard: the staff has one.
    expect(h.data.mode, RenderMode.staff);
    expect(h.data.keyboardVisible, isTrue);
    expect(ready, findsOneWidget);
    await h.close();
  });

  testWidgets('without a kit: help opens the choice of the kit', (t) async {
    final h = PlayerHarness(t);
    await h.open(
      document: sampleDrumDocument(),
      port: null,
      overrides: [isAndroidProvider.overrideWithValue(false)],
    );
    expect(unplugged, findsOneWidget);
    await h.tap('opening-help');
    expect(find.byKey(const Key('instrument-auto')), findsOneWidget);
    await h.close();
  });

  testWidgets('plugging the keyboard in is enough', (t) async {
    final h = PlayerHarness(t);
    await h.open(port: null, ports: const ['Piano']);
    expect(unplugged, findsOneWidget);
    h.midi.connected = 'Piano';
    await t.pump(const Duration(seconds: 3));
    await h.settle();
    expect(ready, findsOneWidget);
    await h.close();
  });
}
