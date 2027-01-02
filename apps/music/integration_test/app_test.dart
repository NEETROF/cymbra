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

// End-to-end test driving the REAL app: it builds and loads the native Rust
// library (cargokit) and exercises the genuine flutter_rust_bridge path
// (RustLib.init, parse_musicxml, layout_systems, midiEventStream). No MIDI
// hardware is required — the computer-keyboard fallback covers the input path.
// Run locally with `flutter test integration_test -d macos`; in CI it runs on
// the Linux desktop engine under Xvfb.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:music/main.dart';
import 'package:music/services/connectivity_service.dart';
import 'package:music/courses/course_manifest.dart';
import 'package:music/services/course_catalog_service.dart';
import 'package:music/services/file_picker_service.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/services/score_asset_source.dart';
import 'package:music/services/score_upload_service.dart';
import 'package:music/services/token_store.dart';
import 'package:music/src/rust/frb_generated.dart';
import 'package:music/state/app_locale.dart';
import 'package:music/state/drums_access.dart';
import 'package:music/state/onboarding_notifier.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/state/session_notifier.dart';

import 'support/fixture_score.dart';

/// Optional pause (ms) held between steps so a *visible* `flutter drive` run is
/// watchable. Zero by default — CI and `flutter test` pass no `--dart-define`,
/// so the gate stays fast — and set by `melos run integration`. Override with
/// `--dart-define=WATCH_MS=1500`.
const int _watchMs = int.fromEnvironment('WATCH_MS');

/// Pins the app to English with no persisted language, so localized strings are
/// deterministic on any host (the dev machine may report a non-English locale or
/// carry a persisted language choice from the real app).
///
/// [firstRunDone] seeds the first-run flags (change: add-welcome-onboarding) so
/// a test whose subject is *not* onboarding boots straight into the app; pass
/// `false` to exercise the real first-launch sequence.
List<Override> _englishLocaleOverrides({bool firstRunDone = true}) => [
  deviceLocaleProvider.overrideWithValue(const Locale('en')),
  preferencesServiceProvider.overrideWithValue(
    _MemoryPrefs(firstRunDone ? {Onboarding.welcomePrefsKey: 'true'} : null),
  ),
];

/// An in-memory [PreferencesService], so [AppLocale] resolves to the pinned
/// device locale instead of any language stored by the real app, and the
/// first-run flow can record its own steps without touching device storage.
class _MemoryPrefs implements PreferencesService {
  _MemoryPrefs([Map<String, String>? seed]) : _store = {...?seed};

  final Map<String, String> _store;

  @override
  Future<String?> getString(String key) async => _store[key];
  @override
  Future<void> setString(String key, String value) async => _store[key] = value;
  @override
  Future<void> remove(String key) async => _store.remove(key);
}

/// A connectivity seam that never touches `connectivity_plus`. On the headless
/// Linux CI the real plugin talks to NetworkManager over D-Bus, which is absent,
/// so its listener throws a late async error that fails the test *after* it
/// completed. This fake (always online, no streams) keeps the run deterministic —
/// connectivity is not what these tests exercise.
class _FakeConnectivity implements ConnectivityService {
  const _FakeConnectivity();
  @override
  Stream<void> get onOnline => const Stream<void>.empty();
  @override
  Stream<bool> get onlineStatus => const Stream<bool>.empty();
  @override
  Future<bool> isOnline() async => true;

  @override
  Future<bool> isDefinitelyOffline() async => false;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => await RustLib.init());

  /// Real-time pause so the current screen is visible (no-op when [_watchMs]==0).
  Future<void> watch(WidgetTester tester) => _watchMs > 0
      ? tester.pump(Duration(milliseconds: _watchMs))
      : Future.value();

  // The first run of a real install, which no other test covers: the one above
  // resumes a guest session, so it never sees the welcome. Here the routing has
  // nothing stored, and the point is that what stands between a new user and the
  // library is an OFFER, never a wall (change: open-app-without-sign-in-wall).
  testWidgets('first launch: instrument → piece → player → library, without '
      'signing in', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final tokens = _FreshTokenStore();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          drumsEnabledProvider.overrideWithValue(true),
          scoreAssetSourceProvider.overrideWithValue(
            const FixtureScoreAssetSource(),
          ),
          // No tokens and no guest choice: the welcome is reached the way a new
          // install reaches it, not by seeding a session that skips it.
          tokenStoreProvider.overrideWithValue(tokens),
          connectivityServiceProvider.overrideWithValue(
            const _FakeConnectivity(),
          ),
          ..._englishLocaleOverrides(firstRunDone: false),
        ],
        child: const CymbraApp(),
      ),
    );
    Future<void> settle([int frames = 8]) async {
      for (var i = 0; i < frames; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await settle();

    // One question, answered in one tap; the entry screen is never in the way.
    expect(find.text('What do you want to play?'), findsOneWidget);
    expect(
      find.byKey(const Key('entry-guest')),
      findsNothing,
      reason: 'the entry screen is a wall; the first run must not hit it',
    );
    await watch(tester);
    await tester.tap(find.byKey(const Key('first-launch-piano')));
    await settle();

    // Then a piece, which opens the player: two taps, no account.
    await watch(tester);
    await tester.tap(
      find.byKey(
        const Key('first-piece-catalog-01a2a827-6782-71a3-8fa4-37b4e780d276'),
      ),
    );
    await settle(25);
    // The settings show before the first piece.
    final play = find.byKey(const Key('play-settings-done'));
    expect(play, findsOneWidget);
    await watch(tester);
    await tester.tap(play);
    await settle();

    // Leaving before the end asks for nothing: the pieces are still there.
    await tester.tap(find.byTooltip('Back to library'));
    await settle(12);
    expect(
      find.byKey(
        const Key('first-piece-catalog-01a2a827-6782-71a3-8fa4-37b4e780d276'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('first-launch-skip')));
    await settle(12);

    // The home, as a guest — and the choice was persisted, so a relaunch
    // would not ask again.
    expect(find.text('What will your first piece be?'), findsOneWidget);
    expect(find.byKey(const Key('entry-guest')), findsNothing);
    expect(await tokens.isGuest(), isTrue);
    expect(await tokens.readTokens(), isNull);
    await watch(tester);
  });

  testWidgets('library → score → plays, keyboard input, render modes', (
    tester,
  ) async {
    // The desktop/tablet-first UI is laid out for a realistic viewport; pin a
    // desktop size so the headless CI window (defaults to ~800x600) doesn't
    // overflow the dense top/transport bars.
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // Drive a test-owned score fixture (not the app's shipping assets, which
    // change independently) — still parsed/laid out by the real Rust bridge.
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          scoreCatalogProvider.overrideWithValue(const [kFixtureCatalogEntry]),
          scoreAssetSourceProvider.overrideWithValue(
            const FixtureScoreAssetSource(),
          ),
          // Boot straight into the home: a guest session skips the entry
          // screen, and the in-memory store keeps the test off platform secure
          // storage (no Keychain/libsecret keyring in headless CI).
          tokenStoreProvider.overrideWithValue(const _GuestTokenStore()),
          // Avoid the real connectivity_plus plugin (no D-Bus on headless CI).
          connectivityServiceProvider.overrideWithValue(
            const _FakeConnectivity(),
          ),
          // Pin English + in-memory prefs so localized strings are deterministic
          // regardless of the host device locale or any persisted language. This
          // test starts from a genuine first launch (nothing recorded yet).
          ..._englishLocaleOverrides(firstRunDone: false),
        ],
        child: const CymbraApp(),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    // The first launch is for a user with no session at all — this one resumed
    // a guest session, so it lands straight on the home. Pick the
    // fixture score.
    expect(find.text('What will your first piece be?'), findsOneWidget);
    await watch(tester);
    final entry = find.text('Ode to Joy (theme)');
    expect(entry, findsOneWidget);
    await tester.tap(entry);

    // Let navigation + asset load + the real bridge parse/layout settle.
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    // The settings show before the first piece — leave them.
    final startSetup = find.byKey(const Key('play-settings-done'));
    expect(startSetup, findsOneWidget);
    await watch(tester);
    await tester.tap(startSetup);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    // Player chrome for the loaded score (parsed over the bridge).
    expect(find.textContaining('Ode to Joy'), findsWidgets);
    await watch(tester);

    // Transport: play.
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);
    await tester.tap(find.byIcon(Icons.play_arrow));
    await tester.pump();
    expect(find.byIcon(Icons.pause), findsOneWidget);
    await watch(tester);

    // Computer-keyboard fallback: press and release C4.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyA);
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
    await tester.pump();

    // Cycle the three rendering modes: Cascade → Staff → Partition → Cascade.
    await tester.tap(find.text('Staff'));
    await tester.pump();
    await watch(tester);
    await tester.tap(find.text('Partition'));
    await tester.pump(const Duration(milliseconds: 100));
    await watch(tester);
    await tester.tap(find.text('Cascade'));
    await tester.pump();
    await watch(tester);
  });

  // A lesson sends the learner to the REAL player — real Rust parse and layout —
  // and takes them back. Courses come from the server, which this offline run
  // cannot reach: the lesson is served by hand (change: add-music-piece-lessons).
  testWidgets('a lesson opens its piece in the player and takes it back', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          scoreAssetSourceProvider.overrideWithValue(
            const FixtureScoreAssetSource(),
          ),
          courseCatalogServiceProvider.overrideWithValue(
            const _PieceLessonCatalog(),
          ),
          tokenStoreProvider.overrideWithValue(const _GuestTokenStore()),
          connectivityServiceProvider.overrideWithValue(
            const _FakeConnectivity(),
          ),
          deviceLocaleProvider.overrideWithValue(const Locale('en')),
          // Without an account, the lessons are those the device has kept.
          preferencesServiceProvider.overrideWithValue(
            _MemoryPrefs({
              Onboarding.welcomePrefsKey: 'true',
              'courses.listing.v1':
                  '[{"id":"it-piece","schemaVersion":2,"instrument":"piano",'
                  '"unit":"u1","unitTitle":{"en":"First notes"},'
                  '"sortOrder":107,"title":{"en":"Your turn"}}]',
            }),
          ),
        ],
        child: const CymbraApp(),
      ),
    );
    Future<void> settle([int frames = 8]) async {
      for (var i = 0; i < frames; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await settle(12);
    await tester.tap(find.text('Path').first);
    await settle(12);
    await watch(tester);
    await tester.tap(find.byKey(const Key('path-start')));
    await settle();
    await tester.tap(find.byKey(const Key('lesson-next')));
    await settle(4);
    expect(find.text('Goal: 60%'), findsOneWidget);
    await watch(tester);
    await tester.tap(find.byKey(const Key('piece-play')));
    await settle(25);

    // The player at once, without its first settings.
    expect(find.byKey(const Key('onscreen-keyboard')), findsOneWidget);
    expect(find.byKey(const Key('play-settings-done')), findsNothing);
    expect(find.textContaining('Lesson · '), findsOneWidget);
    await watch(tester);

    // Left before it begins, the step waits where it was.
    await tester.tap(find.byTooltip('Back to library'));
    await settle(12);
    expect(find.byKey(const Key('piece-play')), findsOneWidget);
    expect(find.text('Goal: 60%'), findsOneWidget);
  });

  testWidgets('score import: pick → check, declare and add', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final upload = _RecordingUpload();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          scoreCatalogProvider.overrideWithValue(const []),
          tokenStoreProvider.overrideWithValue(const _GuestTokenStore()),
          // Avoid the real connectivity_plus plugin (no D-Bus on headless CI).
          connectivityServiceProvider.overrideWithValue(
            const _FakeConnectivity(),
          ),
          // Pin English so the localized difficulty labels are deterministic
          // regardless of the host device locale or persisted language, and mark
          // the first run as done — the wizard, not onboarding, is the subject.
          ..._englishLocaleOverrides(),
          // Signed-in-equivalent so the contribution entry point is shown; the
          // picker and backend upload are faked, but validation/preview run on
          // the REAL Rust bridge (the point of an integration test).
          canUseOnlineServicesProvider.overrideWithValue(true),
          filePickerProvider.overrideWithValue(const _FixturePicker()),
          scoreUploadServiceProvider.overrideWithValue(upload),
        ],
        child: const CymbraApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    // Open the catalogue from the rail, then the upload wizard from its bar
    // (the contribute action lives there). Tooltips are
    // localized and the app is pinned to English here, so match the EN strings.
    await tester.tap(find.byKey(const Key('rail-catalogue')));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await watch(tester);
    await tester.tap(find.byKey(const Key('hub-add')));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await watch(tester);

    // Import: pick the fixture; the real bridge validates it.
    await tester.tap(find.text('Choose a file'));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await watch(tester);

    // Server-parity metadata derived by the real parser (Ode to Joy / Beethoven),
    // above the real engraved preview.
    expect(find.textContaining('Ode to Joy'), findsWidgets);
    expect(find.text('Key signature'), findsOneWidget);

    // Declare and add on the same page.
    await tester.tap(find.text('Intermediate'));
    await tester.pump();
    await tester.tap(find.text('I am the author'));
    await tester.pump();
    await tester.tap(find.textContaining('I certify'));
    await tester.pump();
    await watch(tester);
    await tester.tap(find.text('Add to my scores'));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    // Submitted the real bytes + chosen inputs; result shown.
    expect(upload.uploads, hasLength(1));
    expect(upload.uploads.single.level, PracticeLevel.intermediate);
    expect(upload.uploads.single.basis, RightsBasis.author);
    expect(find.text('1 score added'), findsOneWidget);
    await watch(tester);
  });
}

/// A [FilePickerService] that returns the MusicXML fixture bytes (no native
/// picker), so the wizard's real FFI validation runs against known content.
class _FixturePicker implements FilePickerService {
  const _FixturePicker();

  @override
  Future<PickedScoreFile?> pickScore() async => PickedScoreFile(
    name: 'ode-to-joy.musicxml',
    bytes: Uint8List.fromList(utf8.encode(kFixtureScoreXml)),
  );

  @override
  Future<List<PickedScoreFile>> pickScores() async => [(await pickScore())!];
}

/// A [ScoreUploadService] that records the submit inputs instead of hitting gRPC.
class _RecordingUpload implements ScoreUploadService {
  @override
  Future<void> propose({
    required String scoreId,
    required String license,
    required bool attestation,
    String attribution = '',
    String? resubmissionNote,
  }) async {}

  final List<({PracticeLevel level, RightsBasis basis, int len})> uploads = [];

  @override
  Future<ContributedScore> upload({
    required Uint8List data,
    required String filename,
    required PracticeLevel level,
    required RightsBasis rightsBasis,
    required bool rightsAck,
    String? fallbackTitle,
    String? fallbackComposer,
  }) async {
    uploads.add((level: level, basis: rightsBasis, len: data.length));
    return ContributedScore(
      id: 'contrib-1',
      level: level,
      createdAt: DateTime.utc(2026),
      measureCount: 2,
      timeSig: '4/4',
      keyFifths: 0,
      title: 'Ode to Joy',
    );
  }

  @override
  Future<List<ContributedScore>> listMyScores() async => const [];

  @override
  Future<List<ContributedScore>> listMyScoresInCollection(
    String collectionId,
  ) async => const [];

  @override
  Future<List<ScoreCollection>> listCollections() async => const [];

  @override
  Future<ScoreCollection> createCollection(String name) async =>
      ScoreCollection(id: 'c1', name: name, createdAt: DateTime.utc(2026));

  @override
  Future<void> renameCollection(String id, String name) async {}

  @override
  Future<void> deleteCollection(String id) async {}

  @override
  Future<void> addToCollection(String collectionId, String scoreId) async {}

  @override
  Future<void> removeFromCollection(
    String collectionId,
    String scoreId,
  ) async {}

  @override
  Future<UploadAllowance> uploadAllowance() async =>
      const UploadAllowance(remaining: 100, max: 100, windowDays: 7);
  @override
  Future<void> deleteScore(String id) async {}
  @override
  Future<void> setFavorite(String id, bool favorite) async {}

  @override
  Future<ScoreBytesResult> fetchScoreBytes(
    String id, {
    String? ifNoneMatch,
  }) async => ScoreBytesResult(data: Uint8List(0), etag: '', unchanged: false);
}

/// In-memory [TokenStore] reporting a persisted guest choice, so [SessionGate]
/// routes straight to the library without touching platform secure storage.
/// A genuinely fresh install: no tokens and no guest choice, so the routing has
/// nothing to resume and the welcome is shown — which is the whole subject of the
/// first-run test. Unlike [_GuestTokenStore] it RECORDS the guest choice, because
/// "Continue without an account" writing it is what the test is checking.
class _FreshTokenStore implements TokenStore {
  bool _guest = false;

  @override
  Future<bool> isGuest() async => _guest;

  @override
  Future<StoredTokens?> readTokens() async => null;

  @override
  Future<void> writeTokens(StoredTokens tokens) async {}

  @override
  Future<void> setGuest() async => _guest = true;

  @override
  Future<void> clear() async => _guest = false;
}

class _GuestTokenStore implements TokenStore {
  const _GuestTokenStore();

  @override
  Future<bool> isGuest() async => true;

  @override
  Future<StoredTokens?> readTokens() async => null;

  @override
  Future<void> writeTokens(StoredTokens tokens) async {}

  @override
  Future<void> setGuest() async {}

  @override
  Future<void> clear() async {}
}

/// One lesson with the piece of the fixture.
class _PieceLessonCatalog implements CourseCatalogService {
  const _PieceLessonCatalog();

  @override
  Future<List<CourseListing>> listCourses() async => const [
    CourseListing(
      id: 'it-piece',
      schemaVersion: 2,
      unit: 'u1',
      unitTitle: {'en': 'First notes'},
      sortOrder: 107,
      title: {'en': 'Your turn'},
    ),
  ];

  @override
  Future<String?> getCourseManifestJson(String id) async => '''
{
  "schemaVersion": 2, "id": "it-piece", "title": {"en": "Your turn"},
  "blocks": [
    {"type": "text", "text": {"en": "Your turn."}},
    {"type": "piece", "score": {"bundled": "ode-to-joy"}, "hands": "right",
     "speed": 0.5, "waitMode": true, "title": {"en": "Ode to Joy"}},
    {"type": "text", "text": {"en": "Well done."}}
  ]
}
''';
}
