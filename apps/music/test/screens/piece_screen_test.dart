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
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/components/sheet_loading.dart';
import 'package:music/screens/open_score.dart';
import 'package:music/screens/player_screen.dart';
import 'package:music/state/notation_data.dart';
import 'package:music/state/notation_notifier.dart';
import 'package:music/state/score_catalog.dart';

import '../support/player_harness.dart';

/// A [Notation] that says what each try gives.
class _Tries extends Notation {
  _Tries(this._answers);

  final List<NotationData> _answers;

  @override
  NotationData build() =>
      _answers.length > 1 ? _answers.removeAt(0) : _answers.single;
}

class _Launcher extends ConsumerWidget {
  const _Launcher();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: TextButton(
      onPressed: () => openScore(context, ref, kHarnessPiece),
      child: const Text('open'),
    ),
  );
}

const _offline = NotationData(failure: ScoreLoadFailure.offlineUnavailable);

void main() {
  Future<PlayerHarness> open(
    WidgetTester t,
    List<NotationData> answers, {
    Size size = const Size(1400, 900),
  }) async {
    final h = PlayerHarness(t);
    await h.open(
      size: size,
      screen: const _Launcher(),
      overrides: [notationProvider.overrideWith(() => _Tries(answers))],
    );
    await h.tap(find.text('open'));
    return h;
  }

  testWidgets('a piece that loads opens the player', (t) async {
    final h = PlayerHarness(t);
    await h.open(screen: const _Launcher());
    await h.tap(find.text('open'));
    expect(find.byType(SheetLoading), findsOneWidget);
    await h.settle(12);
    expect(find.byType(PlayerScreen), findsOneWidget);
    expect(h.data.armed, isTrue);

    // Back: the piece is left, whoever opened it is there.
    await h.tap(find.byIcon(Icons.arrow_back));
    await h.settle();
    expect(find.text('open'), findsOneWidget);
    await h.close();
  });

  for (final size in const [Size(1400, 900), Size(844, 390)]) {
    testWidgets('offline, it says so and can try again ($size)', (t) async {
      final h = await open(t, [_offline, const NotationData()], size: size);
      await h.settle();
      expect(find.text('Not on this device yet'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);

      await h.tap('piece-retry');
      expect(find.byType(SheetLoading), findsOneWidget);
      expect(t.takeException(), isNull);
      await h.close();
    });
  }

  testWidgets('offline, the way back leaves the piece', (t) async {
    final h = await open(t, [_offline]);
    await h.settle();
    await h.tap('piece-back');
    await h.settle();
    expect(find.text('open'), findsOneWidget);
    expect(h.container.read(selectedScoreProvider), isNull);
    await h.close();
  });

  for (final (failure, message) in [
    (ScoreLoadFailure.generic, 'Could not load this score.'),
    // Said in a window of its own, on the page the player came from.
    (ScoreLoadFailure.rateLimited, 'A little break?'),
    (ScoreLoadFailure.notFound, 'This piece is no longer available'),
  ]) {
    testWidgets('$failure goes back with its message', (t) async {
      final h = await open(t, [NotationData(failure: failure)]);
      await h.settle(24);
      expect(find.byType(SheetLoading), findsNothing);
      expect(find.text(message), findsOneWidget);
      await h.close();
    });
  }
}
