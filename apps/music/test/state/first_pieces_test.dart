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

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/state/drums_access.dart';
import 'package:music/state/first_pieces.dart';
import 'package:music/state/instrument_context.dart';

List<FirstPiece> _read(AppInstrument instrument, {required bool drums}) {
  final container = ProviderContainer(
    overrides: [drumsEnabledProvider.overrideWithValue(drums)],
  );
  addTearDown(container.dispose);
  return container.read(firstPiecesProvider(instrument));
}

void main() {
  for (final instrument in AppInstrument.values) {
    test('$instrument has three pieces, included in the app, of the length '
        'that is announced', () {
      final pieces = _read(instrument, drums: true);
      expect(pieces, hasLength(3));
      for (final piece in pieces) {
        final file = File(piece.entry.assetPath).readAsStringSync();
        final part = file.substring(0, file.indexOf('</part>'));
        expect(
          RegExp(r'<measure\b').allMatches(part).length,
          piece.bars,
          reason: piece.entry.id,
        );
        expect(piece.entry.openingNotes, isNotNull);
      }
    });
  }

  test('drums hidden meanwhile leave the piano pieces', () {
    expect(
      _read(AppInstrument.drums, drums: false).first.entry.titleIn('fr'),
      'Hymne à la joie',
    );
  });
}
