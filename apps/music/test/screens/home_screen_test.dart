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

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:music/components/opening_staff.dart';
import 'package:music/components/swap_window.dart';
import 'package:music/courses/course_manifest.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/screens/help_screen.dart';
import 'package:music/screens/home_screen.dart';
import 'package:music/screens/home_view.dart';
import 'package:music/screens/my_scores_screen.dart';
import 'package:music/screens/settings_screen.dart';
import 'package:music/services/connectivity_service.dart';
import 'package:music/services/course_catalog_service.dart';
import 'package:music/services/daily_session_service.dart';
import 'package:music/services/midi_service.dart';
import 'package:music/services/offline_score_cache.dart';
import 'package:music/services/play_sync_service.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/services/score_upload_service.dart';
import 'package:music/services/catalog_service.dart';
import 'package:music/services/streak_service.dart';
import 'package:music/services/token_store.dart';
import 'package:music/state/account_pieces.dart';
import 'package:music/state/app_area.dart';
import 'package:music/state/drums_access.dart';
import 'package:music/state/favorites_index_store.dart';
import 'package:music/state/help_questions.dart';
import 'package:music/state/home_pieces.dart';
import 'package:music/state/instrument_context.dart';
import 'package:music/state/music_data_erasure.dart';
import 'package:music/state/now_provider.dart';
import 'package:music/state/play_activity.dart';
import 'package:music/state/practice_places.dart';
import 'package:music/state/recent_pieces.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/state/session_notifier.dart';
import 'package:music/state/session_state.dart';
import 'package:music/state/streak_notifier.dart';
import 'package:music/state/today_ledger.dart';

import '../support/auth_fakes.dart';
import '../support/auth_harness.dart';
import '../support/daily_session_fakes.dart';
import '../support/fakes.dart';
import '../support/localized.dart';
import '../support/prefs_fakes.dart';
import 'home_screen_test.mocks.dart';

const _tokens = StoredTokens(accessToken: 'a', refreshToken: 'r');

/// Pieces of the catalogue, which are not included in the app.
const _catalogue = [
  CatalogEntry(
    id: 'saved',
    title: 'Gymnopédie n° 1',
    composer: 'Erik Satie',
    assetPath: '',
    level: PracticeLevel.beginner,
    catalogId: 'c1',
    openingNotes: '1 G2 2 3/4 r/4 F5/4 A5/4 | G5/4 F5/4 C5/4',
  ),
  CatalogEntry(
    id: 'other',
    title: 'Frère Jacques',
    composer: '',
    assetPath: '',
    level: PracticeLevel.beginner,
    catalogId: 'c2',
  ),
];

@GenerateNiceMocks([
  MockSpec<CatalogService>(),
  MockSpec<ConnectivityService>(),
  MockSpec<CourseCatalogService>(),
  MockSpec<CourseProgressService>(),
  MockSpec<OfflineScoreCache>(),
  MockSpec<PlaySyncService>(),
  MockSpec<ScoreUploadService>(),
  MockSpec<StreakService>(),
])
void main() {
  // A Wednesday.
  final now = DateTime(2026, 12, 16, 18);

  /// The app as the shell finds it: with the session already known.
  Future<ProviderContainer> open(
    WidgetTester tester, {
    bool guest = false,
    bool drums = false,
    bool online = true,
    bool connected = false,
    Set<String> onDevice = const {},
    List<CourseListing> lessons = const [],
    Set<int> serverDays = const {},
    Set<String> lessonsDone = const {},
    int streak = 0,
    Future<List<AccountPiece>>? onServer,
  }) async {
    final connectivity = MockConnectivityService();
    when(connectivity.isOnline()).thenAnswer((_) async => online);
    when(connectivity.isDefinitelyOffline()).thenAnswer((_) async => !online);
    when(connectivity.onlineStatus).thenAnswer((_) => const Stream.empty());
    final cache = MockOfflineScoreCache();
    when(cache.has(any)).thenAnswer(
      (call) async => onDevice.contains(call.positionalArguments.single),
    );
    final courses = MockCourseCatalogService();
    when(courses.listCourses()).thenAnswer((_) async => lessons);
    final plays = MockPlaySyncService();
    when(plays.getPlayActivity(any)).thenAnswer(
      (_) async => PlayActivity(
        days: [
          for (final day in serverDays)
            DayActivity(day: DateTime(2026, 12, day), count: 1, avgSyncPct: 50),
        ],
        totalSessions: serverDays.length,
      ),
    );
    when(plays.playedPieces()).thenAnswer((_) => onServer ?? Future.value([]));
    final progress = MockCourseProgressService();
    when(progress.progress()).thenAnswer(
      (_) async => [
        for (final id in lessonsDone)
          CourseProgressRecord(
            courseId: id,
            completed: true,
            passed: false,
            bestSyncPct: null,
          ),
      ],
    );
    final streaks = MockStreakService();
    when(
      streaks.getStreak(),
    ).thenAnswer((_) async => StreakView.none.copyWith(current: streak));
    final catalog = MockCatalogService();
    when(catalog.listSaved()).thenAnswer((_) async => const []);
    final uploads = MockScoreUploadService();
    when(uploads.listMyScores()).thenAnswer((_) async => const []);
    final container = ProviderContainer(
      overrides: [
        dailySessionServiceProvider.overrideWithValue(FakeDailySessionServer()),
        ...authOverrides(
          store: guest
              ? FakeTokenStore(guest: true)
              : FakeTokenStore(tokens: _tokens),
          account: FakeAccountService(account: fakeAccount(handle: 'ada')),
        ),
        preferencesServiceProvider.overrideWithValue(
          FakePreferencesService({
            InstrumentContext.prefsKey: jsonEncode({
              'context': drums ? 'drums' : 'keyboard',
              'choiceOffered': true,
            }),
          }),
        ),
        drumsEnabledProvider.overrideWithValue(true),
        nowFnProvider.overrideWithValue(() => now),
        connectivityServiceProvider.overrideWithValue(connectivity),
        offlineScoreCacheProvider.overrideWithValue(cache),
        courseCatalogServiceProvider.overrideWithValue(courses),
        courseProgressServiceProvider.overrideWithValue(progress),
        streakServiceProvider.overrideWithValue(streaks),
        playSyncServiceProvider.overrideWithValue(plays),
        catalogServiceProvider.overrideWithValue(catalog),
        scoreUploadServiceProvider.overrideWithValue(uploads),
        midiServiceProvider.overrideWithValue(
          FakeMidiService(connected: connected ? 'Kit' : null),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.read(sessionNotifierProvider);
    while (container.read(sessionNotifierProvider) is SessionUnknown) {
      await tester.pump(const Duration(milliseconds: 10));
    }
    return container;
  }

  Future<void> show(
    WidgetTester tester,
    ProviderContainer container, {
    Size size = const Size(1224, 900),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: localizedApp(const HomeScreen(), locale: const Locale('en')),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> play(
    ProviderContainer container,
    Iterable<CatalogEntry> entries, {
    double? score,
  }) async {
    final pieces = container.read(recentPiecesProvider.notifier);
    for (final entry in entries) {
      final drums = entry.instrument == ScoreInstrument.percussion;
      await (score == null
          ? pieces.markPlayed(entry, isPercussion: drums)
          : pieces.recordRun(
              entry,
              isPercussion: drums,
              run: RunCount(score: score, atSpeed: true, withoutWait: true),
            ));
    }
  }

  List<CatalogEntry> included(ProviderContainer container) =>
      container.read(scoreCatalogProvider);

  testWidgets('a known player is never welcomed as a new one', (tester) async {
    final answer = Completer<List<AccountPiece>>();
    final container = await open(tester, onServer: answer.future);
    await show(tester, container);
    expect(find.byType(HomeView), findsNothing);
    expect(find.byType(HomeWaitingView), findsOneWidget);
    expect(find.bySemanticsLabel('Your pieces are on their way'), findsOne);
    answer.complete([
      AccountPiece(entry: _catalogue.first, playedAt: now, best: 72),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('Your three spots'), findsNothing);
    expect(find.text('Gymnopédie n° 1'), findsOneWidget);
    expect(find.textContaining('72'), findsWidgets);
  });

  testWidgets('without an answer in time, the home of a new player', (
    tester,
  ) async {
    final container = await open(
      tester,
      onServer: Completer<List<AccountPiece>>().future,
    );
    await show(tester, container);
    expect(find.text('Your three spots'), findsNothing);
    await tester.pump(RecentPieces.firstAnswer);
    await tester.pumpAndSettle();
    expect(find.text('Your three spots'), findsOneWidget);
  });

  testWidgets('nothing played: three included pieces, easiest first', (
    tester,
  ) async {
    final container = await open(tester);
    await show(tester, container);
    expect(find.text('Your three spots'), findsOneWidget);
    final names = [
      for (final staff in tester.widgetList<Tooltip>(
        find.byWidgetPredicate(
          (w) => w is Tooltip && (w.message ?? '').startsWith('Play '),
        ),
      ))
        staff.message,
    ];
    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(names, [
      for (final entry in included(container).take(3))
        l10n.homePlayPiece(entry.displayTitle(l10n)),
    ]);
    expect(find.byType(OpeningStaff), findsNWidgets(3));
  });

  test('the included pieces are listed from the easiest level', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    for (final drums in [false, true]) {
      final levels = [
        for (final entry in included(container))
          if ((entry.instrument == ScoreInstrument.percussion) == drums)
            entry.level.index,
      ];
      expect(levels, [...levels]..sort());
    }
  });

  testWidgets('one piece: it is on the big card, never suggested again', (
    tester,
  ) async {
    final container = await open(tester);
    final first = included(container).first;
    await play(container, [first]);
    await show(tester, container);
    expect(find.text(first.titleIn('en')), findsOneWidget);
    expect(find.text('No score yet'), findsOneWidget);
    expect(find.textContaining('To discover'), findsNWidgets(3));
  });

  testWidgets(
    'five good pieces: every place is free, the latest ones can be replayed',
    (tester) async {
      final container = await open(tester);
      await play(container, [
        ...included(
          container,
        ).where((e) => e.instrument != ScoreInstrument.percussion).take(3),
        ..._catalogue,
      ], score: 61.6);
      await show(tester, container);
      // Good enough on the first try: no place is taken.
      expect(find.text('3 free spots'), findsOneWidget);
      expect(find.byKey(const Key('home-latest')), findsNothing);
      expect(find.text('Replay whenever you like'), findsOneWidget);
      expect(find.text('62% · just freed its spot'), findsOneWidget);
      expect(find.text('62% · 28% to go'), findsNWidgets(2));
      expect(find.textContaining('To discover'), findsNothing);
    },
  );

  testWidgets(
    'a piece in progress is set aside for another one, from the home',
    (tester) async {
      final container = await open(tester);
      await play(container, _catalogue, score: 40);
      await show(tester, container);
      expect(find.text('1 free spot'), findsOneWidget);
      final next = included(container).first;
      final l10n = lookupAppLocalizations(const Locale('en'));
      await tester.tap(
        find.byTooltip('Swap Gymnopédie n° 1 for another piece'),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(SwapRow).first,
          matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SwapWindow), findsNothing);
      final played = container.read(recentPiecesProvider).requireValue;
      expect([
        for (final p in played)
          if (p.holdsPlace) p.entry.id,
      ], unorderedEquals(['other', next.id]));
      // Its score stays, and it is the first to come back.
      final aside = played.singleWhere((p) => p.entry.id == 'saved');
      expect(aside.best, 40);
      expect(find.text(next.displayTitle(l10n)), findsOneWidget);
    },
  );

  testWidgets('the link of the row opens every score', (tester) async {
    final container = await open(tester);
    await play(container, _catalogue, score: 40);
    await show(tester, container);
    await tester.tap(find.byKey(const Key('home-scores')));
    await tester.pumpAndSettle();
    expect(find.byType(MyScoresScreen), findsOneWidget);
  });

  testWidgets('drums and piano have their own pieces', (tester) async {
    final container = await open(tester, drums: true);
    await play(container, _catalogue);
    await show(tester, container);
    expect(find.text('Your three spots'), findsOneWidget);
    expect(find.text('Drums not connected'), findsOneWidget);
    await tester.tap(find.text('Help'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<HelpScreen>(find.byType(HelpScreen)).question,
      HelpQuestion.device,
    );
  });

  testWidgets('connected drums are said to be', (tester) async {
    final container = await open(tester, drums: true, connected: true);
    await show(tester, container);
    expect(find.text('Drums connected'), findsOneWidget);
    expect(find.text('Your kit'), findsOneWidget);
  });

  testWidgets('offline, only what the device keeps can be played', (
    tester,
  ) async {
    final container = await open(
      tester,
      online: false,
      onDevice: {'catalog:c1'},
    );
    await play(container, [..._catalogue, included(container).first]);
    await show(tester, container);
    expect(find.textContaining('Offline'), findsOneWidget);
    expect(find.byTooltip('Resume Gymnopédie n° 1'), findsOneWidget);
    expect(find.byTooltip('Resume Frère Jacques'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (w) => w is Icon && w.semanticLabel == 'With the network',
      ),
      findsOneWidget,
    );
    expect(find.text('Resume'), findsOneWidget);
  });

  testWidgets('offline without any played piece on the device, included ones '
      'are offered', (tester) async {
    final container = await open(tester, online: false);
    await play(container, [
      for (var i = 0; i < 5; i++)
        CatalogEntry(
          id: 'far$i',
          title: 'Far $i',
          composer: '',
          assetPath: '',
          level: PracticeLevel.beginner,
          catalogId: 'far$i',
        ),
    ]);
    await show(tester, container);
    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(find.text('When back online'), findsOneWidget);
    expect(find.text('Playable right now'), findsOneWidget);
    for (final entry in included(container).take(3)) {
      final play = l10n.homePlayPiece(entry.displayTitle(l10n));
      expect(find.byTooltip(play), findsOneWidget);
    }
  });

  testWidgets('every lesson done: the card says so and leads to the path', (
    tester,
  ) async {
    const lessons = [
      CourseListing(id: 'l1', schemaVersion: 1, title: {'en': 'Find C'}),
      CourseListing(id: 'l2', schemaVersion: 1, title: {'en': 'Next'}),
    ];
    final container = await open(
      tester,
      lessons: lessons,
      lessonsDone: {'l1', 'l2'},
    );
    container.listen(currentAreaProvider, (_, _) {});
    await show(tester, container);
    expect(find.text('Every lesson is done'), findsOneWidget);
    expect(find.text('Next lesson'), findsNothing);
    await tester.tap(find.text('Review'));
    await tester.pump();
    expect(container.read(currentAreaProvider), AppArea.path);
  });

  testWidgets('the week joins the days of the server and of the device', (
    tester,
  ) async {
    // The 13th is the Sunday before.
    final container = await open(tester, serverDays: {13, 14});
    await play(container, [_catalogue.first]);
    await show(tester, container);
    expect(container.read(playedDaysOfWeekProvider), {1, 3});
    expect(find.text('2 days out of 7'), findsOneWidget);
  });

  // change: add-music-daily-session
  testWidgets('the card goes on with the day, then leads to the path', (
    tester,
  ) async {
    const lessons = [
      CourseListing(id: 'l1', schemaVersion: 1, title: {'en': 'Find C'}),
      CourseListing(id: 'l2', schemaVersion: 1, title: {'en': 'Next'}),
      CourseListing(id: 'l3', schemaVersion: 1, title: {'en': 'Last'}),
    ];
    final container = await open(tester, lessons: lessons, lessonsDone: {'l1'});
    container.listen(currentAreaProvider, (_, _) {});
    await show(tester, container);
    expect(find.text('Today’s session'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);
    expect(find.text('0 of 2'), findsOneWidget);
    final ledger = container.read(todayLedgerProvider.notifier);
    await ledger.markLesson('l2');
    await tester.pumpAndSettle();
    expect(find.text('Last'), findsOneWidget);
    expect(find.text('1 of 2'), findsOneWidget);
    await ledger.markLesson('l3');
    await tester.pumpAndSettle();
    expect(find.text('That’s it for today'), findsOneWidget);
    await tester.tap(find.text('See the path'));
    await tester.pump();
    expect(container.read(currentAreaProvider), AppArea.path);
  });

  testWidgets('the first lesson is offered', (tester) async {
    const lessons = [
      CourseListing(id: 'l1', schemaVersion: 1, title: {'en': 'Find C'}),
      CourseListing(id: 'l2', schemaVersion: 1, title: {'en': 'Next'}),
    ];
    final container = await open(tester, lessons: lessons);
    await show(tester, container);
    expect(find.text('First lesson'), findsOneWidget);
    expect(find.text('Find C'), findsOneWidget);
  });

  for (final size in const [Size(1224, 900), Size(820, 440)]) {
    testWidgets('without a lesson its card is left out, $size', (tester) async {
      await show(tester, await open(tester), size: size);
      expect(find.text('First lesson'), findsNothing);
      expect(find.text('Choose a piece'), findsOneWidget);
    });
  }

  testWidgets('a guest has the sign-in and the settings in the phone header', (
    tester,
  ) async {
    await show(
      tester,
      await open(tester, guest: true),
      size: const Size(820, 440),
    );
    expect(find.byIcon(Icons.person), findsNothing);
    await tester.tap(find.byKey(const Key('home-settings')));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home-sign-in')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sign-in-invitation')), findsOneWidget);
  });

  testWidgets('a player has the settings in the phone header, and comes back '
      'to the home', (tester) async {
    await show(tester, await open(tester), size: const Size(820, 440));
    await tester.tap(find.byKey(const Key('home-settings')));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home-settings')), findsOneWidget);
  });

  testWidgets('the streak opens from the week and from the flame', (
    tester,
  ) async {
    for (final (size, entry) in const [
      (Size(1224, 900), Key('home-week')),
      (Size(820, 440), Key('home-streak')),
    ]) {
      await show(tester, await open(tester), size: size);
      await tester.tap(find.byKey(entry));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('streak-sheet')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the home leads to the profile and to the catalogue', (
    tester,
  ) async {
    final container = await open(tester);
    container.listen(currentAreaProvider, (_, _) {});
    await show(tester, container, size: const Size(820, 440));
    await tester.tap(find.byIcon(Icons.person));
    await tester.pumpAndSettle();
    expect(container.read(currentAreaProvider), AppArea.profile);
    await tester.tap(find.text('Choose a piece'));
    await tester.pumpAndSettle();
    expect(container.read(currentAreaProvider), AppArea.catalogue);
  });

  testWidgets('the favourites are kept for offline use from the home', (
    tester,
  ) async {
    final container = await open(tester);
    final catalog = container.read(catalogServiceProvider);
    when(catalog.listSaved()).thenAnswer(
      (_) async => const [
        CatalogHit(
          id: 'c9',
          title: 'Saved',
          composer: '',
          level: PracticeLevel.beginner,
          license: 'CC0-1.0',
          source: 'test',
          timeSig: '4/4',
          keyFifths: 0,
        ),
      ],
    );
    await show(tester, container);
    final kept = await container
        .read(favoritesIndexStoreProvider)
        .read(container.read(currentUserIdProvider)!);
    expect(kept.single.title, 'Saved');
  });

  testWidgets('deleting the account forgets the pieces it played', (
    tester,
  ) async {
    final container = await open(tester);
    await play(container, [_catalogue.first]);
    await show(tester, container);
    final prefs = container.read(preferencesServiceProvider);
    final key = recentPiecesKey(container.read(currentUserIdProvider));
    expect(await prefs.getString(key), isNotNull);
    await container.read(sessionNotifierProvider.notifier).deleteAccount();
    await tester.pumpAndSettle();
    expect(await prefs.getString(key), isNull);
  });

  for (final size in const [Size(1224, 900), Size(820, 440)]) {
    testWidgets('an erasure empties the home without a restart, $size', (
      tester,
    ) async {
      const lessons = [
        CourseListing(id: 'l1', schemaVersion: 1, title: {'en': 'Find C'}),
        CourseListing(id: 'l2', schemaVersion: 1, title: {'en': 'Next'}),
      ];
      final container = await open(
        tester,
        lessons: lessons,
        lessonsDone: {'l1'},
        serverDays: {14, 15},
        streak: 4,
      );
      await play(container, _catalogue, score: 61.6);
      await play(container, included(container).take(1), score: 40);
      await show(tester, container, size: size);
      expect(find.byKey(const Key('home-latest')), findsOneWidget);
      expect(find.text('Next'), findsOneWidget);
      expect(find.textContaining('62%'), findsWidgets);
      expect(container.read(playedDaysOfWeekProvider), {1, 2, 3});
      expect(container.read(streakProvider).value?.current, 4);

      // The server holds nothing any more, and the page stays open.
      final plays =
          container.read(playSyncServiceProvider) as MockPlaySyncService;
      when(
        plays.getPlayActivity(any),
      ).thenAnswer((_) async => const PlayActivity(days: [], totalSessions: 0));
      when(
        container.read(courseProgressServiceProvider).progress(),
      ).thenAnswer((_) async => const []);
      when(
        container.read(streakServiceProvider).getStreak(),
      ).thenAnswer((_) async => StreakView.none);
      await container.read(musicDataErasureProvider.notifier).erase();
      await tester.pumpAndSettle();

      expect(container.read(musicDataErasureProvider), MusicErasure.done);
      expect(find.text('Your three spots'), findsOneWidget);
      expect(find.byKey(const Key('home-latest')), findsNothing);
      expect(find.textContaining('62%'), findsNothing);
      expect(find.text('First lesson'), findsOneWidget);
      expect(find.text('Find C'), findsOneWidget);
      expect(container.read(playedDaysOfWeekProvider), isEmpty);
      expect(container.read(streakProvider).value?.current, 0);
    });
  }
}
