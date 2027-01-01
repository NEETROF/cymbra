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
import 'package:music/screens/score_hub_screen.dart';
import 'package:music/services/audio_service.dart';
import 'package:music/services/catalog_service.dart';
import 'package:music/services/catalogue_filing_service.dart';
import 'package:music/services/connectivity_service.dart';
import 'package:music/services/midi_service.dart';
import 'package:music/services/notation_engine.dart';
import 'package:music/services/offline_score_cache.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/services/score_upload_service.dart';
import 'package:music/src/rust/api/musicxml.dart' show ScoreDocument;
import 'package:music/state/drums_access.dart';
import 'package:music/state/instrument_context.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/state/session_notifier.dart';

import 'fakes.dart';
import 'localized.dart';
import 'notation_fakes.dart';
import 'prefs_fakes.dart';

/// A catalogue in memory that answers level and composer filters, and records
/// what it was asked. Hand-written: a search is a computation over its rows.
class FakeHubCatalog implements CatalogService {
  FakeHubCatalog(this.rows, {this.error, this.fetchError, this.total});

  final List<CatalogHit> rows;

  /// Thrown by every search, and by the favourites, while set.
  Object? error;
  Object? fetchError;

  /// The searches wait for it while set.
  Future<void>? gate;
  int? total;
  final Set<String> saved = {};
  final List<String> saveCalls = [];
  final List<({String query, String? author, CatalogFilters filters})>
  searches = [];
  List<ComposerSuggestion> composers = const [];
  final List<(String, ScoreInstrument?)> composerCalls = [];

  @override
  Future<CatalogSearchPage> search({
    String query = '',
    String? author,
    PracticeLevel? level,
    CatalogFilters filters = const CatalogFilters(),
    int limit = 20,
    int offset = 0,
  }) async {
    searches.add((query: query, author: author, filters: filters));
    if (gate case final gate?) await gate;
    if (error case final error?) throw error;
    final found = [
      for (final h in rows)
        if ((level == null || h.level == level) &&
            (author == null || h.composer == author) &&
            '${h.title} ${h.composer}'.toLowerCase().contains(
              query.toLowerCase(),
            ))
          h,
    ];
    final page = found.skip(offset).take(limit).toList();
    return CatalogSearchPage(
      hits: page,
      nextOffset: offset + page.length,
      total: total ?? found.length,
    );
  }

  @override
  Future<List<ComposerSuggestion>> suggestComposers(
    String text, {
    ScoreInstrument? instrument,
  }) async {
    composerCalls.add((text, instrument));
    return composers;
  }

  @override
  Future<void> save(String catalogId) async {
    saved.add(catalogId);
    saveCalls.add(catalogId);
  }

  @override
  Future<void> remove(String catalogId) async => saved.remove(catalogId);

  @override
  Future<List<CatalogHit>> listSaved() async {
    if (error case final error?) throw error;
    return [
      for (final h in rows)
        if (saved.contains(h.id)) h,
    ];
  }

  @override
  Future<ScoreBytesResult> fetchScoreBytes(
    String catalogId, {
    String? ifNoneMatch,
  }) async {
    if (fetchError case final error?) throw error;
    return ScoreBytesResult(data: Uint8List(0), etag: '', unchanged: false);
  }

  @override
  Future<Uint8List> getOfflineCacheKey() async => Uint8List(0);

  @override
  Future<CatalogAccessState?> dailyAccess() async => null;

  @override
  Future<CatalogAccessState?> unlockForToday(String catalogId) async => null;
}

/// The player's scores and collections in memory.
class FakeHubUploads implements ScoreUploadService {
  FakeHubUploads({
    List<ContributedScore> mine = const [],
    List<ScoreCollection> collections = const [],
  }) : mine = [...mine],
       collections = [...collections];

  final List<ContributedScore> mine;
  final List<ScoreCollection> collections;
  final List<(String, bool)> favoriteCalls = [];
  final List<({String id, String license, String author, String? note})>
  proposeCalls = [];
  final List<String> calls = [];

  /// Thrown by the next changes while set.
  Object? changeError;
  Object? proposeError;

  /// Thrown when the collections are read, while set.
  Object? collectionsError;

  /// A server from before the scores named their collections.
  bool namesCollections = true;

  void _change(String call) {
    if (changeError case final error?) throw error;
    calls.add(call);
  }

  void _refile(String id, List<String> Function(List<String> inside) change) {
    final i = mine.indexWhere((s) => s.id == id);
    if (i >= 0) mine[i] = _filed(mine[i], change(mine[i].collectionIds));
  }

  ContributedScore _filed(ContributedScore s, List<String> collectionIds) =>
      ContributedScore(
        id: s.id,
        title: s.title,
        composer: s.composer,
        level: s.level,
        createdAt: s.createdAt,
        measureCount: s.measureCount,
        timeSig: s.timeSig,
        keyFifths: s.keyFifths,
        favorite: s.favorite,
        proposalStatus: s.proposalStatus,
        rightsBasis: s.rightsBasis,
        openingNotes: s.openingNotes,
        collectionIds: collectionIds,
      );

  @override
  Future<List<ContributedScore>> listMyScores() async => [
    for (final s in mine) namesCollections ? s : _filed(s, const []),
  ];

  @override
  Future<List<ContributedScore>> listMyScoresInCollection(
    String collectionId,
  ) async => [
    for (final s in mine)
      if (s.collectionIds.contains(collectionId))
        namesCollections ? s : _filed(s, const []),
  ];

  @override
  Future<List<ScoreCollection>> listCollections() async {
    if (collectionsError case final error?) throw error;
    return [...collections];
  }

  @override
  Future<ScoreCollection> createCollection(String name) async {
    _change('create $name');
    final created = ScoreCollection(
      id: 'c${collections.length + 1}',
      name: name,
      createdAt: DateTime.utc(2026),
    );
    collections.insert(0, created);
    return created;
  }

  @override
  Future<void> renameCollection(String id, String name) async =>
      _change('rename $id $name');

  @override
  Future<void> deleteCollection(String id) async {
    _change('delete $id');
    collections.removeWhere((c) => c.id == id);
  }

  @override
  Future<void> addToCollection(String collectionId, String scoreId) async {
    _change('add $scoreId to $collectionId');
    _refile(scoreId, (inside) => [...inside, collectionId]);
  }

  @override
  Future<void> removeFromCollection(String collectionId, String scoreId) async {
    _change('take $scoreId from $collectionId');
    _refile(
      scoreId,
      (inside) => [
        for (final id in inside)
          if (id != collectionId) id,
      ],
    );
  }

  @override
  Future<UploadAllowance> uploadAllowance() async =>
      const UploadAllowance(remaining: 100, max: 100, windowDays: 7);

  @override
  Future<void> deleteScore(String id) async {
    _change('delete score $id');
    mine.removeWhere((s) => s.id == id);
  }

  @override
  Future<void> setFavorite(String id, bool favorite) async =>
      favoriteCalls.add((id, favorite));

  @override
  Future<void> propose({
    required String scoreId,
    required String license,
    required bool attestation,
    String attribution = '',
    String? resubmissionNote,
  }) async {
    if (proposeError case final error?) throw error;
    proposeCalls.add((
      id: scoreId,
      license: license,
      author: attribution,
      note: resubmissionNote,
    ));
  }

  @override
  Future<ScoreBytesResult> fetchScoreBytes(
    String id, {
    String? ifNoneMatch,
  }) async => ScoreBytesResult(data: Uint8List(0), etag: '', unchanged: false);

  @override
  Future<ContributedScore> upload({
    required Uint8List data,
    required String filename,
    required PracticeLevel level,
    required RightsBasis rightsBasis,
    required bool rightsAck,
    String? fallbackTitle,
    String? fallbackComposer,
  }) async => throw UnimplementedError();
}

/// A network that never changes.
class FixedNetwork implements ConnectivityService {
  const FixedNetwork({required this.offline});
  final bool offline;

  @override
  Future<bool> isDefinitelyOffline() async => offline;

  @override
  Future<bool> isOnline() async => !offline;

  @override
  Stream<void> get onOnline => const Stream.empty();

  @override
  Stream<bool> get onlineStatus => const Stream.empty();
}

/// Keeps the filed pieces in memory.
class FakeHubFiling implements CatalogueFilingService {
  final Map<String, CatalogEntry> _filed = {};

  @override
  Future<List<CatalogEntry>> list() async => [
    for (final piece in _filed.values)
      if (piece.collectionIds.isNotEmpty) piece,
  ];

  @override
  Future<void> add(String collectionId, CatalogEntry piece) async =>
      _filed[piece.id] = piece.filedIn([
        collectionId,
        ...?_filed[piece.id]?.collectionIds,
      ]);

  @override
  Future<void> remove(String collectionId, CatalogEntry piece) async =>
      _filed[piece.id] = piece.filedIn([
        for (final id in _filed[piece.id]?.collectionIds ?? const <String>[])
          if (id != collectionId) id,
      ]);
}

ProviderContainer hubContainer({
  FakeHubCatalog? catalog,
  FakeHubUploads? uploads,
  bool signedIn = true,
  AppInstrument? instrument,
  bool offline = false,
  ScoreDocument? document,
  OfflineScoreCache? cache,
  PreferencesService? preferences,
  List<Override> overrides = const [],
}) {
  final c = ProviderContainer(
    overrides: [
      catalogServiceProvider.overrideWithValue(
        catalog ?? FakeHubCatalog(const []),
      ),
      scoreUploadServiceProvider.overrideWithValue(uploads ?? FakeHubUploads()),
      canUseOnlineServicesProvider.overrideWithValue(signedIn),
      catalogueFilingServiceProvider.overrideWithValue(FakeHubFiling()),
      connectivityServiceProvider.overrideWithValue(
        FixedNetwork(offline: offline),
      ),
      preferencesServiceProvider.overrideWithValue(
        preferences ?? FakePreferencesService(),
      ),
      // The real one waits for the disk, which a test of a screen never sees.
      offlineScoreCacheProvider.overrideWithValue(
        cache ?? InMemoryOfflineScoreCache(),
      ),
      drumsEnabledProvider.overrideWithValue(instrument != null),
      if (instrument != null)
        effectiveInstrumentContextProvider.overrideWithValue(instrument),
      notationEngineProvider.overrideWithValue(
        FakeNotationEngine(document: document),
      ),
      midiServiceProvider.overrideWithValue(FakeMidiService()),
      audioServiceProvider.overrideWithValue(RecordingAudioService()),
      scoreSourceProvider.overrideWithValue(FakeScoreSource()),
      ...overrides,
    ],
  );
  addTearDown(c.dispose);
  return c;
}

/// Sizes of the drawings, without the rail of the menu.
const hubTablet = Size(1176, 1032);
const hubPhone = Size(820, 440);

/// A small tablet held upright.
const hubUpright = Size(601, 1133);

Future<void> pumpHub(
  WidgetTester tester,
  ProviderContainer container, {
  Size size = hubTablet,
  Locale locale = const Locale('en'),
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: localizedApp(const ScoreHubScreen(), locale: locale),
    ),
  );
  await settleHub(tester);
  // The timers of the screen end with it.
  addTearDown(() => tester.pumpWidget(const SizedBox()));
}

/// Lets the searches answer, without waiting for what never ends.
Future<void> settleHub(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}
