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

import 'dart:io';
import 'dart:ui' show Locale;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/state/drums_access.dart';
import 'package:music/state/first_pieces.dart';
import 'package:music/state/instrument_context.dart';
import 'package:music/state/score_catalog.dart';

import '../support/ornament_fakes.dart';
import '../support/player_harness.dart';

/// Every word a file prints on its first page, as its title, its composer…
String _creditsOf(String file) => RegExp(
  '<(?:credit-words|creator)[^>]*>([^<]*)<',
).allMatches(file).map((m) => m[1]!).join('\n').toLowerCase();

void main() {
  final container = ProviderContainer(
    overrides: [drumsEnabledProvider.overrideWithValue(true)],
  );
  tearDownAll(container.dispose);
  final pieces = container.read(scoreCatalogProvider);
  String fileOf(CatalogEntry piece) => File(piece.assetPath).readAsStringSync();

  test('each included piece is by the composer its file credits', () {
    final uncredited = <String>[];
    for (final piece in pieces) {
      final surname = piece.composer.split(' ').last.toLowerCase();
      if (!_creditsOf(fileOf(piece)).contains(surname)) {
        uncredited.add(piece.id);
      }
    }
    // A tune nobody signed.
    expect(uncredited, ['twinkle']);
  });

  test('CREDITS.md names the same composer', () {
    final rows = File('assets/scores/CREDITS.md').readAsLinesSync();
    for (final piece in pieces.where((p) => p.composer != 'Cymbra')) {
      final path = piece.assetPath.replaceFirst('assets/scores/', '');
      expect(
        rows.singleWhere((row) => row.startsWith('| `$path`')),
        contains(piece.composer),
      );
    }
  });

  test('the first pieces have the bars they announce', () {
    for (final instrument in AppInstrument.values) {
      for (final piece in container.read(firstPiecesProvider(instrument))) {
        expect(
          '<measure '.allMatches(fileOf(piece.entry)),
          hasLength(piece.bars),
          reason: piece.entry.id,
        );
      }
    }
  });

  group('the prelude', () {
    final prelude = pieces.singleWhere((p) => p.id == 'prelude-e-minor');

    test(
      'is the tenth of the Well-Tempered Clavier, in each language',
      () async {
        Future<(String, String)> shown(String language) async {
          final l10n = await AppLocalizations.delegate.load(Locale(language));
          return (prelude.displayTitle(l10n), prelude.displayComposer(l10n));
        }

        expect(await shown('en'), (
          'Prelude No. 10 in E minor, BWV 855',
          'Johann Sebastian Bach',
        ));
        expect(await shown('fr'), (
          'Prélude n° 10 en mi mineur, BWV 855',
          'Jean-Sébastien Bach',
        ));
        expect((await shown('es')).$1, 'Preludio n.º 10 en mi menor, BWV 855');
        expect((await shown('it')).$1, 'Preludio n. 10 in mi minore, BWV 855');
      },
    );

    testWidgets('has that name in the player, its file having no title', (
      t,
    ) async {
      final h = PlayerHarness(t);
      await h.open(
        piece: prelude,
        locale: const Locale('fr'),
        document: ornamentsDocument(const [], title: null),
      );
      expect(find.text('Prélude n° 10 en mi mineur, BWV 855'), findsOneWidget);
      expect(find.textContaining('Jean-Sébastien Bach'), findsOneWidget);
      await h.close();
    });
  });
}
