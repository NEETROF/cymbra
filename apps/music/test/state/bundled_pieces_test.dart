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
import 'dart:io';
import 'dart:ui' show Locale;

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/services/bundled_credits.dart';
import 'package:music/services/offline_score_cache.dart';
import 'package:music/state/drums_access.dart';
import 'package:music/state/first_pieces.dart';
import 'package:music/state/included_scores.dart';
import 'package:music/state/instrument_context.dart';
import 'package:music/notation/opening_notes.dart';
import 'package:music/state/score_catalog.dart';

import '../support/ornament_fakes.dart';
import '../support/player_harness.dart';

void main() {
  final container = ProviderContainer(
    overrides: [drumsEnabledProvider.overrideWithValue(true)],
  );
  tearDownAll(container.dispose);
  final pieces = container.read(scoreCatalogProvider);
  String fileOf(CatalogEntry piece) => File(piece.assetPath).readAsStringSync();

  final record = [
    for (final row
        in jsonDecode(File('assets/scores/included.json').readAsStringSync())
            as List)
      row as Map<String, dynamic>,
  ];

  test('five pieces for each instrument, each under its catalogue id', () {
    for (final drums in [false, true]) {
      expect(
        pieces.where(
          (p) => (p.instrument == ScoreInstrument.percussion) == drums,
        ),
        hasLength(5),
      );
    }
    for (final piece in pieces) {
      expect(piece.id, 'catalog-${piece.catalogId}');
      expect(includedPiece(piece.catalogId!), piece);
    }
  });

  test('the record, the list and the folder hold the same files', () {
    final folder = [
      for (final file in Directory('assets/scores/included').listSync())
        file.path,
    ];
    expect(pieces.map((p) => p.assetPath), unorderedEquals(folder));
    expect(
      {
        for (final row in record)
          'assets/scores/included/${row['file']}': row['catalog_id'],
      },
      {for (final piece in pieces) piece.assetPath: piece.catalogId},
    );
  });

  for (final row in record) {
    test('${row['file']} is the score that was checked, with its source and a '
        'licence that allows it', () {
      final piece = pieces.singleWhere((p) => p.catalogId == row['catalog_id']);
      final bytes = File(piece.assetPath).readAsBytesSync();
      expect(sha256.convert(bytes).toString(), row['sha256']);
      expect(Uri.parse(row['source_url'] as String).host, isNotEmpty);
      expect(bundledPieceLicences[piece.assetPath], switch (row['license']) {
        'PublicDomain' => BundledLicence.publicDomain,
        'CC0-1.0' => BundledLicence.cc0,
        _ => fail('${row['license']} is not allowed'),
      });
      expect(piece.title, row['title']);
      expect(piece.composer, row['composer']);
      expect(piece.arranger, row['arranger']);
      expect(piece.level.name, row['level']);
      expect({
        for (final lang in ['en', 'fr', 'es', 'it']) lang: piece.titleIn(lang),
      }, row['names']);
    });
  }

  test('each included piece has the bars it announces, and first notes that '
      'can be drawn', () {
    for (final piece in pieces) {
      final file = fileOf(piece);
      expect(
        '<measure '.allMatches(file.substring(0, file.indexOf('</part>'))),
        hasLength(piece.measureCount!),
        reason: piece.title,
      );
      expect(
        OpeningNotes.tryParse(piece.openingNotes!),
        isNotNull,
        reason: piece.title,
      );
    }
  });

  test('CREDITS.md names each file, its composer and where it comes from', () {
    final rows = File('assets/scores/CREDITS.md').readAsLinesSync();
    for (final row in record) {
      expect(
        rows.singleWhere((r) => r.startsWith('| `included/${row['file']}`')),
        allOf(
          contains(row['composer']),
          contains(row['source_url']),
          contains(row['license'] == 'CC0-1.0' ? 'CC0 1.0' : 'Public domain'),
        ),
      );
    }
  });

  test('the first pieces are included ones', () {
    for (final instrument in AppInstrument.values) {
      expect(
        container.read(firstPiecesProvider(instrument)).map((p) => p.entry),
        everyElement(isIn(pieces)),
      );
    }
  });

  test('a score of the catalogue that is included opens from the app', () {
    CatalogEntry hit(String id) => CatalogEntry(
      id: 'catalog-$id',
      catalogId: id,
      title: 'x',
      composer: 'y',
      level: PracticeLevel.beginner,
    );
    final piece = pieces.first;
    expect(hit(piece.catalogId!), piece, reason: 'shown once');
    expect(shippedFileOf(hit(piece.catalogId!)), piece.assetPath);
    expect(offlineCacheKeyFor(hit(piece.catalogId!)), isNull);
    expect(shippedFileOf(hit('other')), isNull);
    expect(offlineCacheKeyFor(hit('other')), 'catalog:other');
    expect(shippedFileOf(lessonOnlyPieces.first), isNotEmpty);
    expect(
      shippedFileOf(
        const CatalogEntry(
          id: 'contrib-1',
          contributedId: '1',
          title: 'x',
          composer: 'y',
          level: PracticeLevel.beginner,
        ),
      ),
      isNull,
    );
  });

  testWidgets('the player shows the name of the piece, not that of its file', (
    t,
  ) async {
    final h = PlayerHarness(t);
    await h.open(
      piece: pieces.singleWhere((p) => p.title == 'Fur Elise'),
      locale: const Locale('fr'),
      document: ornamentsDocument(const [], title: 'Fur Elise'),
    );
    expect(find.text('La Lettre à Élise'), findsOneWidget);
    expect(find.textContaining('Ludwig van Beethoven'), findsOneWidget);
    await h.close();
  });
}
