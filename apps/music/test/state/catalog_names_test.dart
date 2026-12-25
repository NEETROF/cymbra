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

import 'package:flutter_test/flutter_test.dart';
import 'package:music/services/catalog_service.dart';
import 'package:music/state/catalog_names.dart';
import 'package:music/state/saved_catalog_scores.dart';

String _title(Map<String, LocalizedName> names, String language) =>
    resolveCatalogName(names, language, 'Für Elise', (n) => n.title);

void main() {
  test("the app's language wins, then English, then the original", () {
    const names = {
      'en': LocalizedName(title: 'For Elise'),
      'fr': LocalizedName(title: 'La Lettre à Élise'),
    };
    expect(_title(names, 'fr'), 'La Lettre à Élise');
    expect(_title(names, 'it'), 'For Elise');
    expect(_title(const {}, 'fr'), 'Für Elise');
  });

  test('a blank name counts as missing', () {
    const names = {
      'en': LocalizedName(title: 'For Elise'),
      'fr': LocalizedName(title: ' '),
    };
    expect(_title(names, 'fr'), 'For Elise');
  });

  test('a hit without a title keeps an empty original and its names', () {
    final entry = catalogEntryFromHit(
      const CatalogHit(
        id: 'a',
        license: 'CC0',
        source: 'pdmx',
        localizedNames: {'fr': LocalizedName(title: 'Rêverie')},
      ),
    );
    expect(entry.title, isEmpty);
    expect(entry.titleIn('fr'), 'Rêverie');
    expect(entry.titleIn('es'), isEmpty);
  });
}
