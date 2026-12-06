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

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/services/notation_engine.dart';
import 'package:music/services/score_asset_source.dart';
import 'package:music/src/rust/api/musicxml.dart';
import 'package:music/state/notation_data.dart';
import 'package:music/state/notation_notifier.dart';
import 'package:music/state/score_catalog.dart';

// Hand-written doubles: the twin has no code generation step of its own, and
// each stands for one call.
class _Assets implements ScoreAssetSource {
  final List<String> asked = [];

  @override
  Future<Uint8List> load(String assetPath) async {
    asked.add(assetPath);
    return Uint8List.fromList([1, 2, 3]);
  }
}

class _Engine implements NotationEngine {
  _Engine({this.broken = false});

  final bool broken;
  final List<double> widths = [];

  @override
  Future<ScoreDocument> parse(Uint8List bytes) async {
    if (broken) throw const FormatException('not a score');
    return const ScoreDocument(
      meta: ScoreMeta(title: 'A score'),
      staves: 2,
      attributes: Attributes(
        divisions: 1,
        clefs: [],
        keyFifths: 0,
        time: TimeSignature(beats: 4, beatType: 4),
      ),
      instruments: [],
      measures: [],
      playOrder: [],
    );
  }

  @override
  Future<ValidationOutcome> validate(Uint8List bytes) =>
      throw UnimplementedError();

  @override
  List<System> layout(ScoreDocument document, double availableWidth) {
    widths.add(availableWidth);
    return const [];
  }
}

void main() {
  late _Assets assets;

  ProviderContainer container(_Engine engine) {
    assets = _Assets();
    final container = ProviderContainer(
      overrides: [
        scoreAssetSourceProvider.overrideWithValue(assets),
        notationEngineProvider.overrideWithValue(engine),
      ],
    );
    addTearDown(container.dispose);
    // Kept alive as the player screen keeps it.
    container.listen(notationProvider, (_, _) {});
    return container;
  }

  CatalogEntry ode(ProviderContainer container) => container
      .read(scoreCatalogProvider)
      .firstWhere((entry) => entry.id == 'ode-to-joy');

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('nothing is loaded until a score is chosen', () async {
    final c = container(_Engine());
    await settle();

    expect(c.read(notationProvider).hasDocument, isFalse);
    expect(assets.asked, isEmpty);
  });

  test('a chosen score is read from the assets and laid out', () async {
    final engine = _Engine();
    final c = container(engine);

    c.read(selectedScoreProvider.notifier).select(ode(c));
    await settle();
    await settle();

    expect(assets.asked, ['assets/scores/beginner/ode_to_joy.musicxml']);
    expect(c.read(notationProvider).hasDocument, isTrue);
    expect(engine.widths, [800]);
  });

  test(
    'a new width lays the score out again, a small change does not',
    () async {
      final engine = _Engine();
      final c = container(engine);
      c.read(selectedScoreProvider.notifier).select(ode(c));
      await settle();
      await settle();

      c.read(notationProvider.notifier).setAvailableWidth(804);
      c.read(notationProvider.notifier).setAvailableWidth(1200);

      expect(engine.widths, [800, 1200]);
      expect(c.read(notationProvider).availableWidth, 1200);
    },
  );

  test('a score that does not parse is a failure, not a crash', () async {
    final c = container(_Engine(broken: true));

    c.read(selectedScoreProvider.notifier).select(ode(c));
    await settle();
    await settle();

    final notation = c.read(notationProvider);
    expect(notation.hasDocument, isFalse);
    expect(notation.failure, ScoreLoadFailure.generic);
  });
}
