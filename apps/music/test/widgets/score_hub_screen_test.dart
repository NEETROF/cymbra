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
import 'package:mockito/mockito.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:music/widgets/catalogue_piece_panel.dart';
import 'package:music/widgets/score_card.dart';
import 'package:music/state/practice_places.dart';
import 'package:music/state/recent_pieces.dart';
import 'package:music/state/points_movement.dart';
import 'package:music/state/now_provider.dart';
import 'package:music/components/score_curve.dart';
import 'package:music/components/way_scores.dart';
import 'package:music/components/score_bar.dart';
import 'package:music/components/piece_panel.dart';
import 'package:music/components/chips.dart';
import 'package:music/components/filter_panel.dart';
import 'package:music/components/opening_staff.dart';
import 'package:music/components/piece_card.dart';
import 'package:music/components/piece_tile.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/screens/auth/email_sign_up_screen.dart';
import 'package:music/screens/onboarding/sign_in_invitation.dart';
import 'package:music/screens/player_screen.dart';
import 'package:music/screens/score_upload_screen.dart';
import 'package:music/services/auth_service.dart';
import 'package:music/services/catalog_service.dart';
import 'package:music/services/offline_score_cache.dart';
import 'package:music/services/score_preview_service.dart';
import 'package:music/services/score_upload_service.dart';
import 'package:music/services/sound_clip_player.dart';
import 'package:music/state/catalog_search_notifier.dart';
import 'package:music/state/instrument_context.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/state/score_preview_playback.dart';
import 'package:music/state/session_notifier.dart';
import 'package:music/state/usage_tracking_notifier.dart';

import '../support/drawn_catalogue.dart';
import '../support/played_samples.dart';
import '../support/hub_harness.dart';
import '../support/notation_fakes.dart';
import '../support/prefs_fakes.dart';
import 'entry_card_test.mocks.dart';

CatalogHit _hit(
  String id,
  String title, {
  String composer = 'Composer',
  ScoreInstrument? instrument,
  bool preview = false,
}) => CatalogHit(
  id: id,
  title: title,
  composer: composer,
  level: PracticeLevel.intermediate,
  license: 'CC-BY-4.0',
  source: 'pdmx',
  instrument: instrument,
  hasPreview: preview,
);

ContributedScore _upload({
  RightsBasis? rights,
  String? status,
  String? reason,
}) => ContributedScore(
  id: 'u1',
  level: PracticeLevel.beginner,
  createdAt: DateTime.utc(2026, 5),
  measureCount: 4,
  timeSig: '4/4',
  keyFifths: 0,
  title: 'My Upload',
  proposalStatus: status,
  rejectionReason: reason,
  rightsBasis: rights?.wire,
);

Finder _key(String key) => find.byKey(Key(key));

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await settleHub(tester);
}

void main() {
  late AppLocalizations l10n;
  setUpAll(() async {
    l10n = await AppLocalizations.delegate.load(const Locale('en'));
  });

  Future<FakeHubUploads> pumpShelf(
    WidgetTester tester,
    ContributedScore score,
  ) async {
    final uploads = FakeHubUploads(mine: [score]);
    await pumpHub(tester, hubContainer(uploads: uploads));
    await _tap(tester, find.text(l10n.scoreHubMyScores));
    return uploads;
  }

  testWidgets('a card chooses a piece, the panel plays and keeps it', (
    tester,
  ) async {
    final catalog = FakeHubCatalog([
      _hit('c1', 'Clair de Lune', preview: true),
      _hit('c2', 'Prelude'),
    ]);
    await pumpHub(tester, hubContainer(catalog: catalog));
    // On its card and in the panel.
    expect(find.text('Clair de Lune'), findsNWidgets(2));
    expect(_key('hub-extract'), findsOneWidget);

    await _tap(tester, find.text('Prelude'));
    expect(find.text('Prelude'), findsNWidgets(2));
    expect(find.text('Clair de Lune'), findsOneWidget);
    expect(_key('hub-extract'), findsNothing);
    expect(find.byType(PlayerScreen), findsNothing);

    // What answers to the finger is around the icon.
    expect(
      tester.getCenter(
        find.descendant(of: _key('hub-heart'), matching: find.byType(Icon)),
      ),
      tester.getCenter(_key('hub-heart')),
    );
    await _tap(tester, _key('hub-heart'));
    expect(catalog.saveCalls, ['c2']);
  });

  testWidgets('uploads come before the catalogue, alone on the shelf', (
    tester,
  ) async {
    await pumpHub(
      tester,
      hubContainer(
        catalog: FakeHubCatalog([_hit('c1', 'Clair de Lune')]),
        uploads: FakeHubUploads(mine: [_upload()]),
      ),
    );
    expect(find.byType(PieceCard), findsNWidgets(2));
    await _tap(tester, find.text(l10n.scoreHubMyScores));
    expect(find.byType(PieceCard), findsOneWidget);
    expect(find.text('My Upload'), findsWidgets);
  });

  testWidgets('the count is the server total, not the page', (tester) async {
    await pumpHub(
      tester,
      hubContainer(
        catalog: FakeHubCatalog([
          for (var i = 0; i < 25; i++) _hit('c$i', 'Score $i'),
        ]),
      ),
    );
    expect(find.text(l10n.scoreHubResultsCount(25)), findsOneWidget);
    for (var i = 0; i < 2; i++) {
      await tester.drag(find.byType(GridView), const Offset(0, -2500));
      await settleHub(tester);
    }
    expect(find.text('Score 24'), findsOneWidget);
  });

  testWidgets('an own score is given up as a favourite', (tester) async {
    final uploads = await pumpShelf(tester, _upload());
    await _tap(tester, _key('hub-heart'));
    expect(uploads.favoriteCalls, [('u1', false)]);
  });

  testWidgets('an own score is deleted once confirmed', (tester) async {
    final uploads = await pumpShelf(tester, _upload());
    await _tap(tester, _key('hub-delete'));
    await _tap(tester, find.text(l10n.catalogueKeep));
    expect(uploads.calls, isEmpty);
    await _tap(tester, _key('hub-delete'));
    // The button under the piece says the same.
    await _tap(tester, find.text(l10n.catalogueDelete).last);
    expect(uploads.calls, ['delete score u1']);
    expect(find.text(l10n.catalogueMineEmpty), findsOneWidget);
  });

  testWidgets('a score for personal use only is not proposed', (tester) async {
    await pumpShelf(tester, _upload(rights: RightsBasis.privateUse));
    expect(_key('hub-play'), findsOneWidget);
    expect(_key('hub-propose'), findsNothing);
  });

  testWidgets('an own score is proposed, and the answer is said', (
    tester,
  ) async {
    final uploads = await pumpShelf(tester, _upload());
    await _tap(tester, _key('hub-propose'));
    await _tap(tester, _key('propose-attest'));
    await _tap(tester, _key('propose-submit'));
    expect(uploads.proposeCalls.single.id, 'u1');
    expect(uploads.proposeCalls.single.license, 'CC0-1.0');
    expect(find.text('Proposed — pending review.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('a refused score is proposed again with what changed', (
    tester,
  ) async {
    final uploads = await pumpShelf(
      tester,
      _upload(status: 'rejected', reason: 'left hand missing'),
    );
    await _tap(tester, _key('hub-propose'));
    expect(find.textContaining('left hand missing'), findsWidgets);
    await tester.enterText(_key('propose-changed'), 'added it');
    await _tap(tester, _key('propose-attest'));
    await _tap(tester, _key('propose-submit'));
    expect(uploads.proposeCalls.single.note, 'added it');
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('a duplicate is named and changes nothing on screen', (
    tester,
  ) async {
    final uploads = await pumpShelf(tester, _upload());
    uploads.proposeError = const AuthException(
      AuthError.alreadyExists,
      'this score is already in the catalog (019fa309)',
    );
    await _tap(tester, _key('hub-propose'));
    await _tap(tester, _key('propose-attest'));
    await _tap(tester, _key('propose-submit'));
    expect(find.text('This score is already in the catalog.'), findsOneWidget);
    expect(find.textContaining('019fa309'), findsNothing);
    expect(find.text('My Upload'), findsWidgets);
    await tester.pump(const Duration(seconds: 10));
  });

  for (final size in [hubTablet, hubPhone]) {
    testWidgets('a filter is chosen in the panel, then removed '
        '(${size.width})', (tester) async {
      final phone = size == hubPhone;
      final catalog = FakeHubCatalog([_hit('c1', 'Clair de Lune')]);
      await pumpHub(
        tester,
        hubContainer(catalog: catalog, instrument: AppInstrument.keyboard),
        size: size,
      );
      final opener = _key(phone ? 'hub-filters' : 'hub-all-filters');
      await _tap(tester, opener);
      await _tap(tester, find.text(l10n.catalogueUpToEighth));
      expect(catalog.searches.last.filters.maxNoteValue, 8);
      await _tap(tester, _key('hub-filters-apply'));
      expect(_key('hub-filters-apply'), findsNothing);
      // On a phone the button says how many are set, and the panel removes them.
      if (phone) expect(find.text(l10n.catalogueFiltersSet(1)), findsOneWidget);
      if (phone) {
        await _tap(tester, opener);
        await _tap(tester, find.text(l10n.catalogueClearAll));
      } else {
        await _tap(tester, _key('hub-pill-rhythm'));
      }
      expect(catalog.searches.last.filters.maxNoteValue, isNull);
    });
  }

  testWidgets('a filter opens its own answers under it', (tester) async {
    final catalog = FakeHubCatalog([_hit('c1', 'Clair de Lune')]);
    await pumpHub(
      tester,
      hubContainer(catalog: catalog, instrument: AppInstrument.keyboard),
    );
    final pill = _key('hub-pill-rhythm');
    await _tap(tester, pill);
    final answer = find.text(l10n.catalogueUpToEighth);
    expect(answer, findsOneWidget);
    expect(_key('hub-filters-apply'), findsNothing);
    expect(
      tester.getTopLeft(answer).dy,
      greaterThan(tester.getBottomLeft(pill).dy),
    );
    expect(tester.widget<FilterPill>(pill).open, isTrue);

    await _tap(tester, pill);
    expect(answer, findsNothing);

    await _tap(tester, pill);
    await _tap(tester, answer);
    expect(catalog.searches.last.filters.maxNoteValue, 8);
    expect(find.byType(MenuItemButton), findsNothing);
    expect(tester.widget<FilterPill>(pill).selected, isTrue);
  });

  testWidgets('the collections open under their own button', (tester) async {
    final c = hubContainer(
      uploads: FakeHubUploads(
        collections: [
          ScoreCollection(
            id: 'k1',
            name: 'Concert',
            createdAt: DateTime.utc(2026),
          ),
        ],
      ),
    );
    await pumpHub(tester, c);
    await _tap(tester, _key('hub-pill-collection'));
    await _tap(tester, _key('hub-menu-manage'));
    expect(_key('collection-new'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await settleHub(tester);

    await _tap(tester, _key('hub-pill-collection'));
    await _tap(tester, _key('hub-menu-k1'));
    expect(c.read(catalogSearchProvider).collectionId, 'k1');
    expect(_key('hub-collection'), findsOneWidget);
  });

  testWidgets('a filter set applies to the shelf, and is removed there', (
    tester,
  ) async {
    final c = hubContainer(uploads: FakeHubUploads(mine: [_upload()]));
    await pumpHub(tester, c);
    c
        .read(catalogSearchProvider.notifier)
        .setCriteria(const CatalogCriteria(level: PracticeLevel.advanced));
    await settleHub(tester);
    await _tap(tester, find.text(l10n.scoreHubMyScores));
    expect(find.text(l10n.catalogueNothingFilters), findsOneWidget);
    await _tap(tester, _key('hub-pill-level'));
    expect(find.byType(PieceCard), findsOneWidget);
    expect(tester.widget<FilterPill>(_key('hub-pill-level')).selected, isFalse);
  });

  testWidgets('on a phone the three places are one press away, the search '
      'always there', (tester) async {
    final c = hubContainer(
      catalog: FakeHubCatalog([_hit('c1', 'Clair de Lune')])..saved.add('c1'),
      uploads: FakeHubUploads(mine: [_upload()]),
    );
    await pumpHub(tester, c, size: hubPhone);
    for (final place in [
      CatalogPlace.favorites,
      CatalogPlace.mine,
      CatalogPlace.catalogue,
    ]) {
      await _tap(tester, _key('hub-place-${place.name}'));
      expect(c.read(catalogSearchProvider).place, place);
      expect(_key('hub-search').hitTestable(), findsOneWidget);
      expect(_key('hub-add').hitTestable(), findsOneWidget);
    }
  });

  testWidgets('scores for the other instrument are not said to be missing', (
    tester,
  ) async {
    await pumpHub(
      tester,
      hubContainer(
        uploads: FakeHubUploads(mine: [_upload()]),
        instrument: AppInstrument.drums,
      ),
    );
    await _tap(tester, find.text(l10n.scoreHubMyScores));
    expect(find.text(l10n.catalogueNothingFor('Drums')), findsOneWidget);
    expect(find.text(l10n.catalogueMineEmpty), findsNothing);
  });

  testWidgets('a window the first page does not fill gets the next ones', (
    tester,
  ) async {
    await pumpHub(
      tester,
      hubContainer(
        catalog: FakeHubCatalog([
          for (var i = 0; i < 50; i++) _hit('c$i', 'Score $i'),
        ]),
      ),
      size: const Size(2200, 1500),
    );
    await settleHub(tester);
    expect(find.text('Score 24'), findsOneWidget);
  });

  testWidgets('choosing another piece stops the extract', (tester) async {
    final previews = MockScorePreviewService();
    final player = MockSoundClipPlayer();
    when(previews.fetchClip('c1')).thenAnswer((_) async => Uint8List(0));
    final c = hubContainer(
      catalog: FakeHubCatalog([
        _hit('c1', 'Clair de Lune', preview: true),
        _hit('c2', 'Prelude'),
      ]),
      overrides: [
        scorePreviewServiceProvider.overrideWithValue(previews),
        soundClipPlayerProvider.overrideWithValue(player),
        usageCollectionKillSwitchProvider.overrideWithValue(false),
      ],
    );
    await pumpHub(tester, c);
    await _tap(tester, _key('hub-extract'));
    expect(c.read(scorePreviewPlaybackProvider).playingId, 'c1');
    clearInteractions(player);
    await _tap(tester, find.text('Prelude'));
    verify(player.stop()).called(1);
    expect(c.read(scorePreviewPlaybackProvider).playingId, isNull);
  });

  testWidgets('drums have their own filters', (tester) async {
    final catalog = FakeHubCatalog([
      _hit('d1', 'Groove', instrument: ScoreInstrument.percussion),
    ]);
    await pumpHub(
      tester,
      hubContainer(catalog: catalog, instrument: AppInstrument.drums),
    );
    expect(_key('hub-pill-span'), findsNothing);
    await _tap(tester, _key('hub-pill-kit'));
    await _tap(tester, find.text(l10n.catalogueKitMax(3)));
    await _tap(tester, _key('hub-all-filters'));
    await _tap(tester, find.text(l10n.catalogueOpenHiHat));
    final sent = catalog.searches.last.filters;
    expect(sent.maxKitPieces, 3);
    expect(sent.hasOpenHiHat, isTrue);
    expect(sent.instrument, ScoreInstrument.percussion);

    await _tap(tester, find.text('6 and more'));
    expect(catalog.searches.last.filters.minKitPieces, 6);
    expect(catalog.searches.last.filters.maxKitPieces, isNull);
    expect(find.text('6 pieces and more'), findsOneWidget);
  });

  testWidgets('a composer is found by the first letters', (tester) async {
    final catalog =
        FakeHubCatalog([
            _hit('c1', 'Clair de Lune'),
            _hit('c2', 'Trout', composer: 'Schubert, F.'),
          ])
          ..composers = const [
            ComposerSuggestion(name: 'Franz Schubert', author: 'Schubert, F.'),
          ];
    await pumpHub(tester, hubContainer(catalog: catalog));
    await _tap(tester, _key('hub-all-filters'));
    await _tap(tester, _key('hub-filter-composer'));
    await tester.enterText(_key('hub-composer-field'), 'sch');
    await settleHub(tester);
    await _tap(tester, find.byType(NameLine));
    expect(catalog.searches.last.author, 'Schubert, F.');
    expect(find.byType(PieceCard), findsOneWidget);
    expect(find.text('Franz Schubert'), findsOneWidget);
  });

  testWidgets('nothing found offers to remove the filter in the way', (
    tester,
  ) async {
    final c = hubContainer(catalog: FakeHubCatalog([_hit('c1', 'Rondo')]));
    await pumpHub(tester, c);
    c.read(catalogSearchProvider.notifier)
      ..setQuery('rondo')
      ..setCriteria(const CatalogCriteria(level: PracticeLevel.beginner));
    await settleHub(tester);
    expect(find.byType(PieceTile), findsOneWidget);
    await _tap(tester, _key('hub-remove-filter'));
    expect(find.byType(PieceCard), findsOneWidget);
  });

  testWidgets('a word without result says so', (tester) async {
    final c = hubContainer(catalog: FakeHubCatalog(const []));
    await pumpHub(tester, c);
    await tester.enterText(_key('hub-search'), 'zzz');
    await settleHub(tester);
    expect(find.text(l10n.catalogueNothingFor('zzz')), findsOneWidget);
  });

  for (final offline in [true, false]) {
    testWidgets('the catalogue out of reach leaves the pieces of the device '
        '(offline: $offline)', (tester) async {
      final catalog = FakeHubCatalog([
        _hit('c1', 'Clair de Lune'),
      ], error: Exception('down'));
      await pumpHub(tester, hubContainer(catalog: catalog, offline: offline));
      expect(
        find.text(offline ? l10n.catalogueOffline : l10n.catalogueOutage),
        findsOneWidget,
      );
      expect(find.byType(PieceTile), findsWidgets);
      expect(_key('hub-add'), findsOneWidget);
      expect(_key('hub-pill-level'), findsNothing);
      expect(find.textContaining('down'), findsNothing);
      catalog.error = null;
      await _tap(tester, _key('hub-retry'));
      expect(find.byType(PieceCard), findsOneWidget);
    });
  }

  // The only place that lists the favourites and gives them up.
  group('favourites', () {
    late FakeHubCatalog catalog;
    late FakeHubUploads uploads;
    late InMemoryOfflineScoreCache cache;
    late ProviderContainer container;
    late FakePreferencesService preferences;

    /// The app as it starts, with what the device kept.
    ProviderContainer start({bool offline = false}) => hubContainer(
      catalog: catalog,
      uploads: uploads,
      cache: cache,
      preferences: preferences,
      offline: offline,
      document: sampleFourMeasureDocument(),
      overrides: [
        currentUserIdProvider.overrideWithValue('me'),
        // The one of the server would wait for the network.
        recentPiecesProvider.overrideWith(() => SampleRecentPieces(const [])),
      ],
    );

    setUp(() async {
      catalog = FakeHubCatalog([
        _hit('c1', 'Clair de Lune'),
        _hit('c2', 'Prelude'),
        _hit('c3', 'Not kept'),
      ])..saved.addAll(['c1', 'c2']);
      uploads = FakeHubUploads(mine: [_upload()]);
      cache = InMemoryOfflineScoreCache();
      await cache.write('catalog:c1', Uint8List(1), etag: 'a');
      preferences = FakePreferencesService();
      container = start();
    });

    Future<void> openFavorites(WidgetTester tester) async {
      await pumpHub(tester, container);
      await _tap(tester, find.text(l10n.catalogueFavorites));
    }

    testWidgets('all are listed, from the catalogue and from the player', (
      tester,
    ) async {
      await openFavorites(tester);
      expect(find.byType(PieceCard), findsNWidgets(3));
      for (final title in ['My Upload', 'Clair de Lune', 'Prelude']) {
        expect(find.text(title), findsWidgets);
      }
    });

    testWidgets('one is opened', (tester) async {
      await openFavorites(tester);
      await _tap(tester, find.text('Prelude'));
      await _tap(tester, _key('hub-play'));
      await settleHub(tester);
      expect(container.read(selectedScoreProvider)?.catalogId, 'c2');
      expect(find.byType(PlayerScreen), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      // The timers of the player end with the container.
      container.dispose();
    });

    testWidgets('one given up leaves the list', (tester) async {
      await openFavorites(tester);
      await _tap(tester, find.text('Clair de Lune'));
      // Only the heart takes it away: nothing speaks of deleting it.
      expect(find.byIcon(Icons.favorite), findsWidgets);
      expect(_key('hub-delete'), findsNothing);
      expect(_key('hub-report'), findsOneWidget);
      await _tap(tester, _key('hub-heart'));
      expect(catalog.saved, {'c2'});
      expect(find.text('Clair de Lune'), findsNothing);
    });

    Future<ProviderContainer> startOffline(WidgetTester tester) async {
      await pumpHub(tester, container);
      await tester.pumpWidget(const SizedBox());
      catalog.error = Exception('down');
      final offline = start(offline: true);
      await pumpHub(tester, offline);
      return offline;
    }

    testWidgets('without a network, those kept on the device are listed and '
        'open', (tester) async {
      final offline = await startOffline(tester);
      expect(find.widgetWithText(PieceTile, 'Clair de Lune'), findsOneWidget);
      expect(find.text('Prelude'), findsNothing);
      await _tap(
        tester,
        find.byTooltip(l10n.cataloguePlayTitle('Clair de Lune')),
      );
      await settleHub(tester);
      expect(offline.read(selectedScoreProvider)?.catalogId, 'c1');
      expect(find.byType(PlayerScreen), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      offline.dispose();
    });

    testWidgets('without a network and with none on the device, nothing says '
        'there are no favourites', (tester) async {
      await cache.purgeAll();
      await startOffline(tester);
      Future<void> check() async {
        expect(find.text(l10n.catalogueOffline), findsOneWidget);
        // The pieces included in the app are still there.
        expect(find.byType(PieceTile), findsWidgets);
        expect(find.text(l10n.catalogueMineEmpty), findsNothing);
      }

      await check();
      await _tap(tester, find.text(l10n.scoreHubMyScores));
      await check();
    });

    testWidgets('back online after such a start, all are there again', (
      tester,
    ) async {
      await startOffline(tester);
      // Hidden, not given up.
      expect(find.text('Prelude'), findsNothing);
      expect(catalog.saved, {'c1', 'c2'});
      catalog.error = null;
      await _tap(tester, _key('hub-retry'));
      expect(find.byType(PieceTile), findsNothing);
      await _tap(tester, find.text(l10n.catalogueFavorites));
      expect(find.byType(PieceCard), findsNWidgets(3));
    });
  });

  testWidgets('an empty shelf leads to the catalogue or to the import', (
    tester,
  ) async {
    await pumpHub(
      tester,
      hubContainer(catalog: FakeHubCatalog([_hit('c1', 'Clair de Lune')])),
    );
    await _tap(tester, find.text(l10n.scoreHubMyScores));
    await _tap(tester, find.text(l10n.catalogueSee));
    expect(find.byType(PieceCard), findsOneWidget);
    await _tap(tester, _key('hub-add'));
    expect(find.byType(ScoreUploadScreen), findsOneWidget);
  });

  testWidgets('on a phone, the ranking shows the beginning of the piece', (
    tester,
  ) async {
    await pumpHub(
      tester,
      hubContainer(catalog: FakeHubCatalog([_hit('c1', 'Menuet')])),
      size: hubPhone,
    );
    final before = tester.widgetList(find.byType(OpeningStaff)).length;
    await _tap(tester, _key('hub-ranking'));
    expect(find.byType(OpeningStaff), findsNWidgets(before + 1));
  });

  testWidgets('without an account, the included pieces and the way in', (
    tester,
  ) async {
    await pumpHub(tester, hubContainer(signedIn: false));
    expect(find.byType(PieceTile), findsWidgets);
    expect(_key('hub-search'), findsNothing);
    await _tap(tester, _key('hub-create-account'));
    expect(find.byType(EmailSignUpScreen), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await settleHub(tester);
    await _tap(tester, _key('hub-sign-in'));
    expect(find.byType(SignInInvitationScreen), findsOneWidget);
  });

  testWidgets('without an account, an included piece opens', (tester) async {
    final c = hubContainer(
      signedIn: false,
      document: sampleFourMeasureDocument(),
    );
    await pumpHub(tester, c);
    final tile = tester.widget<PieceTile>(find.byType(PieceTile).first);
    await _tap(tester, find.byTooltip(tile.playLabel));
    await settleHub(tester);
    expect(find.byType(PlayerScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });

  testWidgets('a piece that does not load says so, without the error', (
    tester,
  ) async {
    await pumpHub(
      tester,
      hubContainer(
        catalog: FakeHubCatalog([
          _hit('c1', 'Clair de Lune'),
        ], fetchError: StateError('boom')),
      ),
    );
    await _tap(tester, _key('hub-play'));
    await settleHub(tester);
    expect(find.text('Could not load this score.'), findsOneWidget);
    expect(find.textContaining('boom'), findsNothing);
    expect(find.byType(PlayerScreen), findsNothing);
    await tester.pump(const Duration(seconds: 5));
  });

  for (final (error, title, button, mine) in [
    (
      AuthError.notFound,
      (AppLocalizations l) => l.scoreGoneTitle,
      (AppLocalizations l) => l.scoreGoneChoose,
      false,
    ),
    (
      AuthError.rateLimited,
      (AppLocalizations l) => l.scorePauseTitle,
      (AppLocalizations l) => l.scorePauseMine,
      true,
    ),
  ]) {
    testWidgets('a piece refused ($error) leads to others', (tester) async {
      final c = hubContainer(
        catalog: FakeHubCatalog([
          _hit('c1', 'Clair de Lune'),
        ], fetchError: AuthException(error)),
      );
      await pumpHub(tester, c);
      await _tap(tester, _key('hub-play'));
      await settleHub(tester);
      expect(find.text(title(l10n)), findsOneWidget);
      await _tap(tester, find.text(button(l10n)));
      expect(c.read(catalogSearchProvider).myScoresOnly, mine);
    });
  }

  testWidgets('held upright, the sheet stands under the list and the filters '
      'take their place', (tester) async {
    final c = hubContainer(
      catalog: FakeHubCatalog([
        for (var i = 0; i < 9; i++) _hit('c$i', 'Piece $i', preview: true),
      ]),
    );
    await pumpHub(tester, c, size: hubUpright);
    expect(_key('hub-all-filters'), findsNothing);
    final panel = find.byType(CataloguePiecePanel);
    final list = find.byType(PieceCard).first;
    expect(
      tester.getTopLeft(panel).dy,
      greaterThan(tester.getTopLeft(list).dy + 200),
    );
    expect(
      tester.getSize(panel).width,
      greaterThan(tester.getSize(list).width * 1.8),
    );

    await _tap(tester, _key('hub-filters'));
    expect(panel, findsNothing);
    expect(find.byType(PieceCard), findsNothing);
    await _tap(tester, _key('hub-filters-apply'));
    expect(panel, findsOneWidget);
  });

  // A screen that overflows throws: each view, in every language, with large
  // text, on both sizes.
  for (final locale in AppLocalizations.supportedLocales) {
    for (final size in [hubTablet, hubPhone, hubUpright]) {
      testWidgets('nothing overflows: $locale, ${size.width}', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        final c = hubContainer(
          catalog: FakeHubCatalog([
            for (var i = 0; i < 9; i++)
              _hit('c$i', 'A piece with quite a long name $i', preview: true),
          ]),
          uploads: FakeHubUploads(
            mine: [_upload(status: 'rejected', reason: 'left hand missing')],
          ),
          instrument: AppInstrument.keyboard,
        );
        await pumpHub(tester, c, size: size, locale: locale);
        final search = c.read(catalogSearchProvider.notifier);
        if (size == hubTablet) {
          await _tap(tester, _key('hub-pill-level'));
          await _tap(tester, _key('hub-pill-level'));
        }
        await _tap(
          tester,
          _key(size == hubTablet ? 'hub-all-filters' : 'hub-filters'),
        );
        await _tap(tester, _key('hub-filters-apply'));
        search.setMyScoresOnly(true);
        await settleHub(tester);
        await _tap(tester, _key('hub-propose'));
        tester.state<NavigatorState>(find.byType(Navigator).first).pop();
        await settleHub(tester);
        search
          ..setMyScoresOnly(false)
          ..setQuery('quite')
          ..setCriteria(const CatalogCriteria(level: PracticeLevel.beginner));
        await settleHub(tester);
        expect(_key('hub-remove-filter'), findsOneWidget);
      });
      testWidgets('nothing overflows without account: $locale, ${size.width}', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        await pumpHub(
          tester,
          hubContainer(signedIn: false),
          size: size,
          locale: locale,
        );
        expect(_key('hub-create-account'), findsOneWidget);
      });
    }
  }

  testWidgets('a drum score opens the player', (tester) async {
    final c = hubContainer(
      catalog: FakeHubCatalog([
        _hit('d1', 'Groove', instrument: ScoreInstrument.percussion),
      ]),
      instrument: AppInstrument.drums,
      document: sampleDrumDocument(),
    );
    await pumpHub(tester, c);
    await _tap(tester, _key('hub-play'));
    await settleHub(tester);
    expect(find.byType(PlayerScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    // The timers of the player end with the container.
    c.dispose();
  });

  group('a piece already played', () {
    PlayedPiece played(
      String id, {
      double? best,
      bool mastered = false,
      List<double> tries = const [],
      PartBest? part,
    }) => PlayedPiece(
      entry: CatalogEntry(
        id: 'catalog-$id',
        title: id,
        composer: '',
        level: PracticeLevel.beginner,
      ),
      instrument: AppInstrument.keyboard,
      playedAt: DateTime(2026, 12, 12),
      best: best,
      mastered: mastered,
      partBests: [?part],
      tryCount: tries.length,
      tries: [
        for (final s in tries)
          (
            at: DateTime(2026, 12, 12),
            score: s,
            way: PlayedWay.whole,
            muted: const {},
            id: null,
          ),
      ],
    );

    CatalogHit hit(String id) => CatalogHit(
      id: id,
      title: id,
      composer: 'Someone',
      level: PracticeLevel.beginner,
      license: 'CC0',
      source: 'mutopia',
      tempoBpm: 72,
      minNoteValue: 16,
    );

    for (final (size, onPhone) in [(hubPhone, true), (hubTablet, false)]) {
      testWidgets('shows its best score, ${onPhone ? 'phone' : 'tablet'}', (
        tester,
      ) async {
        final c = hubContainer(
          catalog: FakeHubCatalog([
            for (final id in [
              'tried', 'mastered', 'elsewhere', 'half', 'single', 'new', //
            ])
              hit(id),
          ]),
          overrides: [
            nowFnProvider.overrideWithValue(() => DateTime(2026, 12, 16)),
            recentPiecesProvider.overrideWith(
              () => SampleRecentPieces([
                played('tried', best: 77.6, tries: const [41, 77.6, 74]),
                played('mastered', best: 94, mastered: true, tries: const [94]),
                // Known by the server alone: no try to draw.
                played('elsewhere', best: 95),
                played(
                  'half',
                  part: (part: (hand: 'right', muted: const {}), score: 85),
                ),
                played(
                  'single',
                  best: 40,
                  tries: const [40],
                ).copyWith(oneHanded: true),
              ]),
            ),
          ],
        );
        await pumpHub(tester, c, size: size);
        final search = c.read(catalogSearchProvider.notifier);
        Future<void> choose(String id) async {
          search.select(
            c
                .read(catalogSearchProvider)
                .entries
                .firstWhere((e) => e.catalogId == id),
          );
          await settleHub(tester);
        }

        List<String> marks() => [
          for (final mark in tester.widgetList<ScoreMark>(
            find.byType(ScoreMark),
          ))
            [
              if (find
                      .descendant(
                        of: find.byWidget(mark),
                        matching: find.byType(WayMark),
                      )
                      .evaluate()
                      .firstOrNull
                  case final hands?)
                (hands.widget as WayMark).letters,
              mark.score,
              if (mark.mastered) 'ok',
            ].join(' '),
        ];
        expect(marks(), [
          'L+R 78%',
          '94% ok',
          'L+R 95%',
          'R 85%',
          // Further down on a phone.
          if (!onPhone) '40%',
        ]);
        // A score leaves no room for the tempo.
        final tempos = [
          for (final card in tester.widgetList<EntryCard>(
            find.byType(EntryCard),
          ))
            if (card.showTempo) card.entry.id,
        ];
        expect(tempos, [if (!onPhone) 'catalog-new']);

        await choose('tried');
        final panel = find.byKey(const Key('hub-score'));
        Finder inPanel(Type type) =>
            find.descendant(of: panel, matching: find.byType(type));
        List<String?> scores() => [
          for (final way in tester.widget<WayScores>(inPanel(WayScores)).ways)
            way.score,
        ];
        expect(scores(), [null, null, '78%']);
        final title = onPhone ? findsNothing : findsOneWidget;
        expect(find.text('Your best scores'), title);
        expect(inPanel(ScoreBar), findsNWidgets(3));
        expect(inPanel(ScoreCurve), onPhone ? findsNothing : findsOneWidget);
        expect(find.text('Played 3 times'), title);
        expect(find.textContaining('frees the spot'), findsNothing);
        // The score takes the place of the facts; a filter has the same name.
        final rhythm = find.descendant(
          of: find.byType(CataloguePiecePanel),
          matching: find.text('Rhythm'),
        );
        expect(rhythm, findsNothing);

        await choose('elsewhere');
        expect(inPanel(ScoreCurve), findsNothing);
        expect(
          tester.widget<ScoreBar>(inPanel(ScoreBar).last).masteredAt,
          double.infinity,
        );

        await choose('half');
        expect(scores(), ['85%', null, null]);
        expect(find.text('With both hands, 60% frees the spot.'), title);

        // Nothing for a second hand: one score.
        await choose('single');
        expect(find.text('Your best score'), findsOneWidget);
        expect(inPanel(WayScores), findsNothing);
        expect(inPanel(ScoreBar), onPhone ? findsOneWidget : findsNothing);

        await choose('new');
        expect(panel, findsNothing);
        expect(rhythm, findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('of the drums, without part of the kit', (tester) async {
      for (final size in [hubPhone, hubTablet]) {
        final c = hubContainer(
          catalog: FakeHubCatalog(drawnBeats),
          instrument: AppInstrument.drums,
          overrides: [
            nowFnProvider.overrideWithValue(() => playedNow),
            recentPiecesProvider.overrideWith(
              () => SampleRecentPieces([
                playedSample(
                  drawnBeats.first.title!,
                  playedNow,
                  const [],
                  mixed: mixedTries(playedNow, 'P62 P85'),
                ),
              ]),
            ),
          ],
        );
        await pumpHub(tester, c, size: size);
        expect(find.text('In part'), findsOneWidget);
        expect(find.byType(WayMark), findsNothing);
        final cards = tester.widgetList<EntryCard>(find.byType(EntryCard));
        expect(cards.first.barsOnly, size == hubPhone);
        final ways = tester.widget<WayScores>(find.byType(WayScores)).ways;
        expect(ways.map((w) => (w.name, w.score)), [
          ('Without the kick', '85%'),
          ('Whole kit', null),
        ]);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      }
    });

    test('says when the last try was, in words that fit', () async {
      final now = DateTime(2026, 12, 16);
      final spoken = {
        'en': [
          'Played once, today',
          'Played 3 times, last yesterday',
          'Played 3 times, last on Saturday',
          'Played 3 times, last on Nov 9',
        ],
        'fr': [
          'Joué 1 fois, aujourd’hui',
          'Joué 3 fois, la dernière hier',
          'Joué 3 fois, la dernière samedi',
          'Joué 3 fois, la dernière le 9 nov.',
        ],
        'es': [
          'Tocada 1 vez, hoy',
          'Tocada 3 veces, la última ayer',
          'Tocada 3 veces, la última el sábado',
          'Tocada 3 veces, la última el 9 nov',
        ],
        'it': [
          'Suonato 1 volta, oggi',
          'Suonato 3 volte, l’ultima ieri',
          'Suonato 3 volte, l’ultima sabato',
          'Suonato 3 volte, l’ultima il 9 nov',
        ],
      };
      for (final MapEntry(key: language, value: words) in spoken.entries) {
        final l10n = await AppLocalizations.delegate.load(Locale(language));
        await initializeDateFormatting(language);
        final days = [
          (1, now),
          (3, DateTime(2026, 12, 15)),
          (3, DateTime(2026, 12, 12)),
          (3, DateTime(2026, 11, 9)),
        ];
        expect([
          for (final (count, day) in days)
            l10n.scoresTriesLast(
              count,
              dayKind(day, now),
              shortDay(l10n, day, now),
            ),
        ], words);
      }
    });
  });
}
