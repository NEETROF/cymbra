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

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:music/screens/player_screen.dart';
import 'package:music/services/audio_service.dart';
import 'package:music/services/catalog_service.dart';
import 'package:music/services/midi_service.dart';
import 'package:music/services/notation_engine.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/services/rating_service.dart';
import 'package:music/state/post_play_rating_notifier.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/state/session_notifier.dart';
import 'package:music/widgets/post_play_rating.dart';

import '../support/fakes.dart';
import '../support/localized.dart';
import '../support/notation_fakes.dart';
import '../support/prefs_fakes.dart';
import 'player_early_exit_test.mocks.dart';

const _entry = CatalogEntry(
  id: 'catalog:c1',
  title: 'Piece',
  composer: 'Composer',
  assetPath: '',
  level: PracticeLevel.beginner,
  catalogId: 'c1',
);

@GenerateNiceMocks([MockSpec<CatalogService>(), MockSpec<RatingService>()])
void main() {
  // change: remove-music-rating-deck — the real player screen, with a score the
  // summary WOULD offer to rate: leaving before the end closes it at once.
  testWidgets('leaving a rateable piece early opens nothing', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final catalog = MockCatalogService();
    when(
      catalog.fetchScoreBytes(any, ifNoneMatch: anyNamed('ifNoneMatch')),
    ).thenAnswer(
      (_) async =>
          ScoreBytesResult(data: Uint8List(1), etag: 'e', unchanged: false),
    );
    final rating = MockRatingService();
    when(
      rating.myRating(catalogId: anyNamed('catalogId')),
    ).thenAnswer((_) async => MyRating.none);
    final container = ProviderContainer(
      overrides: [
        preferencesServiceProvider.overrideWithValue(
          FakePreferencesService({
            'coach_player_tour_seen': 'true',
            'coach_notation_help_seen': 'true',
          }),
        ),
        canUseOnlineServicesProvider.overrideWithValue(true),
        catalogServiceProvider.overrideWithValue(catalog),
        ratingServiceProvider.overrideWithValue(rating),
        notationEngineProvider.overrideWithValue(FakeNotationEngine()),
        midiServiceProvider.overrideWithValue(FakeMidiService()),
        scoreSourceProvider.overrideWithValue(FakeScoreSource()),
        audioServiceProvider.overrideWithValue(RecordingAudioService()),
      ],
    );
    container.read(selectedScoreProvider.notifier).select(_entry);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: localizedApp(
          // Mounted at the root in the app: it resolves the rating ahead.
          PostPlayRatingToastListener(
            child: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const PlayerScreen()),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    // The player runs a ticker, so the tree never settles: pump frames.
    Future<void> frames() async {
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await tester.tap(find.text('open'));
    await frames();
    expect(find.byType(PlayerScreen), findsOneWidget);
    // Close the settings shown at the start, if any.
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    if (find.byType(Dialog).evaluate().isNotEmpty) {
      navigator.pop();
      await frames();
    }
    expect(container.read(postPlayRatingEligibleProvider), isTrue);

    expect(await navigator.maybePop(), isTrue);
    await frames();

    expect(find.byType(PlayerScreen), findsNothing);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('open'), findsOneWidget);
    expect(find.byKey(const Key('post-play-rating-skip')), findsNothing);

    // Providers hold a MIDI timer: dispose inside the test body.
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    container.dispose();
  });
}
