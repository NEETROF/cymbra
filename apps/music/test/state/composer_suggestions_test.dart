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
import 'package:music/services/catalog_service.dart';
import 'package:music/state/composer_suggestions.dart';
import 'package:music/state/instrument_context.dart';
import 'package:music/state/score_catalog.dart';

import '../support/hub_harness.dart';

void main() {
  late FakeHubCatalog catalog;
  late ProviderContainer c;
  setUp(() {
    catalog = FakeHubCatalog(const [])
      ..composers = const [
        ComposerSuggestion(name: 'Franz Schubert', author: 'Schubert, F.'),
      ];
    c = hubContainer(catalog: catalog, instrument: AppInstrument.keyboard);
    addTearDown(c.listen(composerSuggestionsProvider, (_, _) {}).close);
  });
  Future<ComposerSuggestionsState> type(String text) async {
    c.read(composerSuggestionsProvider.notifier).type(text);
    await Future<void>.delayed(const Duration(milliseconds: 340));
    return c.read(composerSuggestionsProvider);
  }

  test('one letter asks nothing', () async {
    expect((await type('s')).names, isNull);
    expect(catalog.composerCalls, isEmpty);
  });

  test('only the last word typed is asked, for the instrument', () async {
    c.read(composerSuggestionsProvider.notifier).type('sc');
    final s = await type('sch');
    expect(catalog.composerCalls, [('sch', ScoreInstrument.keyboard)]);
    expect(s.names?.single.author, 'Schubert, F.');
    expect(s.noMatch, isFalse);
  });

  test('no name at all is said', () async {
    catalog.composers = const [];
    expect((await type('zzz')).noMatch, isTrue);
  });
}
