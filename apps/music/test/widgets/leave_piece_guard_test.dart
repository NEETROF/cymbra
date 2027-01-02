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

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/screens/player_screen.dart';

import '../support/notation_fakes.dart';
import '../support/player_harness.dart';

/// Opens the piece over another page.
class _Library extends StatelessWidget {
  const _Library();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: TextButton(
      onPressed: () => Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const PlayerScreen())),
      child: const Text('library'),
    ),
  );
}

void main() {
  final question = find.text('Leave this piece?');

  Future<PlayerHarness> open(WidgetTester t) async {
    final h = PlayerHarness(t);
    await h.open(
      document: sampleFourMeasureDocument(),
      screen: const _Library(),
    );
    await h.tap(find.text('library'));
    await h.settle(20);
    return h;
  }

  Future<void> back(PlayerHarness h) async {
    await h.tester.binding.handlePopRoute();
    await h.settle(20);
  }

  /// Played up to the middle of the first bar.
  void play(PlayerHarness h) {
    if (h.data.waitMode) h.player.toggleWaitMode();
    h.player
      ..setPlaying(true)
      ..advance(2000);
  }

  testWidgets('a piece not begun is left at once', (t) async {
    final h = await open(t);
    await back(h);
    expect(question, findsNothing);
    expect(find.byType(PlayerScreen), findsNothing);
    await h.close();
  });

  testWidgets('one under way is paused, then goes on', (t) async {
    final h = await open(t);
    play(h);
    await h.settle(2);
    await back(h);
    expect(question, findsOneWidget);
    expect(find.textContaining('its score is not kept'), findsOneWidget);
    expect(h.data.isPlaying, isFalse);
    final stood = h.data.elapsedMs;

    await h.tap('stay-in-piece');
    expect(question, findsNothing);
    expect(h.data.isPlaying, isTrue);
    expect(h.data.elapsedMs, greaterThanOrEqualTo(stood));
    expect(find.byType(PlayerScreen), findsOneWidget);
    await h.close();
  });

  testWidgets('it is left once the player says so', (t) async {
    final h = await open(t);
    play(h);
    await h.settle(2);
    await h.tap(find.byTooltip('Back to library'));
    await h.settle(20);
    expect(question, findsOneWidget);
    await h.tap('leave-piece');
    await h.settle(20);
    expect(find.byType(PlayerScreen), findsNothing);
    expect(find.text('library'), findsOneWidget);
    await h.close();
  });

  testWidgets('a passage has no score to lose', (t) async {
    final h = await open(t);
    h.player.setPracticeRange(1, 2);
    play(h);
    await h.settle(2);
    await back(h);
    expect(find.textContaining('your work on bars 2 and 3'), findsOneWidget);
    await h.close();
  });
}
