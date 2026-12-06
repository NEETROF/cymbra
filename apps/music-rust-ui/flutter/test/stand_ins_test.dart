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
import 'package:music/services/preferences_service.dart';
import 'package:music/state/drums_access.dart';
import 'package:music/state/post_play_rating_notifier.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/state/score_font.dart';
import 'package:music/state/selected_piano.dart';

void main() {
  late ProviderContainer container;

  setUp(() {
    container = ProviderContainer();
    addTearDown(container.dispose);
  });

  test('what is remembered lasts as long as the app runs, no longer', () async {
    final preferences = container.read(preferencesServiceProvider);
    expect(await preferences.getString('hand'), isNull);

    await preferences.setString('hand', 'left');
    expect(await preferences.getString('hand'), 'left');

    await preferences.remove('hand');
    expect(await preferences.getString('hand'), isNull);

    final again = ProviderContainer();
    addTearDown(again.dispose);
    await container.read(preferencesServiceProvider).setString('hand', 'left');
    expect(
      await again.read(preferencesServiceProvider).getString('hand'),
      isNull,
    );
  });

  test('the nine bundled scores are listed, the drum ones among them', () {
    expect(container.read(drumsEnabledProvider), isTrue);

    final catalog = container.read(scoreCatalogProvider);
    expect(catalog, hasLength(9));
    expect(
      catalog.where((e) => e.instrument == ScoreInstrument.percussion),
      hasLength(4),
    );
  });

  test('one piano, and no drum kit is ever installed', () async {
    expect(container.read(selectedPianoProvider), 'upright-piano-kw');

    await container
        .read(scoreFontProvider.notifier)
        .setScoreFamily(percussion: true);
    expect(container.read(scoreFontProvider), KitFontStatus.inactive);
  });

  test('nobody is asked to rate a piece', () {
    expect(
      container.read(postPlayRatingEligibleProvider(reachedEnd: true)),
      isFalse,
    );
  });
}
