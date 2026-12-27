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
import 'package:music/screens/player_screen.dart';
import 'package:music/services/audio_service.dart';
import 'package:music/services/midi_service.dart';
import 'package:music/services/notation_engine.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/services/score_asset_source.dart';
import 'package:music/src/rust/api/musicxml.dart';
import 'package:music/state/player_data.dart';
import 'package:music/state/player_notifier.dart';
import 'package:music/state/player_setup.dart';
import 'package:music/state/score_catalog.dart';

import 'fakes.dart';
import 'localized.dart';
import 'notation_fakes.dart';
import 'prefs_fakes.dart';

const kHarnessPiece = CatalogEntry(
  id: 'sample',
  title: 'Sample Piece',
  composer: 'Tester',
  assetPath: 'assets/scores/beginner/sample.musicxml',
  level: PracticeLevel.beginner,
);

/// The stored answers of a player who has been through the settings of both
/// instruments, the guided tour and the ornament signs: their pieces open directly.
const kSettingsSeen = {
  PlayerSetupNotifier.pianoKey: 'true',
  PlayerSetupNotifier.drumsKey: 'true',
  'coach_player_tour_seen': 'true',
  'coach_ornament_trill_seen': 'true',
  'coach_ornament_mordent_seen': 'true',
  'coach_ornament_lower_mordent_seen': 'true',
  'coach_ornament_turn_seen': 'true',
};

/// The real player screen on a real player, over fake seams.
class PlayerHarness {
  PlayerHarness(this.tester);

  final WidgetTester tester;
  late final ProviderContainer container;
  late final FakeMidiService midi;
  final audio = RecordingAudioService();
  late final FakePreferencesService prefs;

  PlayerData get data => container.read(playerProvider);
  Player get player => container.read(playerProvider.notifier);

  /// Opens [document] (two hands by default). The screen comes down with the
  /// test.
  Future<void> open({
    ScoreDocument? document,
    String? port = 'Piano',
    List<String>? ports,
    Map<String, String> stored = kSettingsSeen,
    Size size = const Size(1400, 900),
    Locale locale = const Locale('en'),
    CatalogEntry piece = kHarnessPiece,
    List<Override> overrides = const [],
    Widget screen = const PlayerScreen(),
  }) async {
    // The view and not only the surface: the format of the app is read from it.
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    midi = FakeMidiService(ports: ports ?? [?port], connected: port);
    prefs = FakePreferencesService(stored);
    container = ProviderContainer(
      overrides: [
        scoreCatalogProvider.overrideWithValue(const [kHarnessPiece]),
        scoreAssetSourceProvider.overrideWithValue(FakeScoreAssetSource()),
        notationEngineProvider.overrideWithValue(
          FakeNotationEngine(document: document),
        ),
        midiServiceProvider.overrideWithValue(midi),
        scoreSourceProvider.overrideWithValue(FakeScoreSource()),
        audioServiceProvider.overrideWithValue(audio),
        preferencesServiceProvider.overrideWithValue(prefs),
        ...overrides,
      ],
    );
    container.read(selectedScoreProvider.notifier).select(piece);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: localizedApp(screen, locale: locale),
      ),
    );
    await settle(12);
  }

  /// A few frames: the screen has a ticker, so it never settles by itself.
  Future<void> settle([int frames = 8]) async {
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> tap(Object target) async {
    final finder = switch (target) {
      final String key => find.byKey(Key(key)),
      final Finder finder => finder,
      _ => throw ArgumentError.value(target),
    };
    await tester.ensureVisible(finder.first);
    await tester.pump();
    await tester.tap(finder.first);
    await settle();
  }

  /// Opens the settings, on the tab of that name when given.
  Future<void> openSettings([String? tab]) async {
    await tap(find.byTooltip('Settings'));
    if (tab != null) await tap(find.text(tab));
  }

  /// Unmounts inside the test: the player owns a periodic timer.
  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    container.dispose();
    await midi.close();
  }
}
