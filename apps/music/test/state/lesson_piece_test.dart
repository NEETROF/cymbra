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
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:music/courses/course_manifest.dart';
import 'package:music/services/catalog_service.dart';
import 'package:music/state/lesson_piece.dart';
import 'package:music/state/included_scores.dart';
import 'package:music/state/score_catalog.dart';

import 'lesson_piece_test.mocks.dart';

@GenerateNiceMocks([MockSpec<CatalogScoreLookup>()])
void main() {
  // change: add-music-piece-lessons
  Future<CatalogEntry?> pieceOf(PieceScoreRef score) {
    final catalog = MockCatalogScoreLookup();
    when(catalog.getCatalogScore('gone')).thenThrow(StateError('unknown'));
    when(catalog.getCatalogScore('cat-1')).thenAnswer(
      (_) async => const CatalogHit(
        id: 'cat-1',
        title: 'Catalogue Minuet',
        composer: 'Someone',
        level: PracticeLevel.intermediate,
        license: 'CC0',
        source: 'pdmx',
      ),
    );
    final container = ProviderContainer(
      overrides: [catalogScoreLookupProvider.overrideWithValue(catalog)],
    );
    addTearDown(container.dispose);
    // Kept alive while it loads.
    container.listen(lessonStepPieceProvider(score), (_, _) {});
    return container.read(lessonStepPieceProvider(score).future);
  }

  test('a piece of the app is found, those of the lessons included', () async {
    final tune = await pieceOf(
      const PieceScoreRef.bundled('au-clair-de-la-lune'),
    );
    expect(tune?.title, 'Au clair de la lune');
    final ode = await pieceOf(const PieceScoreRef.bundled('ode-to-joy'));
    expect(ode?.id, 'ode-to-joy');
    expect(await pieceOf(const PieceScoreRef.bundled('nope')), isNull);
  });

  test('the pieces of the lessons are in no list', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final ids = container.read(scoreCatalogProvider).map((e) => e.id);
    for (final piece in lessonOnlyPieces) {
      expect(ids, isNot(contains(piece.id)));
    }
  });

  test('a piece of the catalogue is looked up, and may be gone', () async {
    final piece = await pieceOf(const PieceScoreRef.catalog('cat-1'));
    expect(piece?.catalogId, 'cat-1');
    expect(await pieceOf(const PieceScoreRef.catalog('gone')), isNull);
  });
}
