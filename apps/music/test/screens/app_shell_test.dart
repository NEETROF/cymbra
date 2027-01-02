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
import 'package:music/screens/my_scores_screen.dart';
import 'package:music/components/area_rail.dart';
import 'package:music/components/discord_invitation.dart';
import 'package:music/components/ranking.dart';
import 'package:music/courses/course_manifest.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/screens/account/set_password_screen.dart';
import 'package:music/screens/app_shell.dart';
import 'package:music/screens/auth/entry_screen.dart';
import 'package:music/screens/auth/handle_onboarding_screen.dart';
import 'package:music/screens/auth/session_gate.dart';
import 'package:music/screens/badges_screen.dart';
import 'package:music/screens/community_screen.dart';
import 'package:music/screens/credits_screen.dart';
import 'package:music/screens/help_screen.dart';
import 'package:music/screens/learning_path_screen.dart';
import 'package:music/screens/lesson_player_screen.dart';
import 'package:music/screens/home_screen.dart';
import 'package:music/screens/onboarding/sign_in_invitation.dart';
import 'package:music/screens/points_screen.dart';
import 'package:music/screens/profile_screen.dart';
import 'package:music/screens/score_hub_screen.dart';
import 'package:music/screens/score_upload_screen.dart';
import 'package:music/screens/settings/account_dialogs.dart';
import 'package:music/screens/settings_screen.dart';
import 'package:music/screens/soundfonts_screen.dart';
import 'package:music/services/account_service.dart';
import 'package:music/services/audio_service.dart';
import 'package:music/services/auth_service.dart';
import 'package:music/services/catalog_service.dart';
import 'package:music/services/course_catalog_service.dart';
import 'package:music/services/daily_session_service.dart';
import 'package:music/services/global_leaderboard_service.dart';
import 'package:music/services/midi_service.dart';
import 'package:music/services/notation_engine.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/services/profile_service.dart';
import 'package:music/services/score_upload_service.dart';
import 'package:music/services/soundfont_catalog_service.dart';
import 'package:music/services/soundfont_preview_service.dart';
import 'package:music/services/soundfont_source.dart';
import 'package:music/services/token_store.dart';
import 'package:music/services/music_data_service.dart';
import 'package:music/services/play_sync_service.dart';
import 'package:music/state/app_area.dart';
import 'package:music/state/community_invite.dart';
import 'package:music/state/drums_access.dart';
import 'package:music/state/instrument_context.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/state/session_notifier.dart';
import 'package:music/widgets/catalogue_guest.dart';

import '../support/auth_fakes.dart';
import '../support/auth_harness.dart';
import '../support/community_samples.dart';
import '../support/daily_session_fakes.dart';
import '../support/fakes.dart';
import '../support/localized.dart';
import '../support/notation_fakes.dart';
import '../support/music_data_fakes.dart';
import '../support/prefs_fakes.dart';
import '../support/profile_scope.dart';
import '../support/soundfont_fakes.dart';
import 'app_shell_test.mocks.dart';

const _pianoLesson = CourseListing(
  id: 'l1',
  schemaVersion: 1,
  title: {'en': 'The staff'},
);
const _drumLesson = CourseListing(
  id: 'd1',
  schemaVersion: 1,
  instrument: 'drums',
  title: {'en': 'The kit'},
);

const _tokens = StoredTokens(accessToken: 'a', refreshToken: 'r');

final _drumsOn = StateProvider<bool>((_) => true);

class _SlowAccountService extends FakeAccountService {
  _SlowAccountService({super.account});

  @override
  Future<Account> getAccount() async {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    return super.getAccount();
  }
}

/// Bounded frames: the next lesson pulses for ever, so nothing ever settles.
Future<void> _frames(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

@GenerateNiceMocks([
  MockSpec<CourseCatalogService>(),
  MockSpec<CatalogService>(),
  MockSpec<ScoreUploadService>(),
  MockSpec<ProfileService>(),
])
void main() {
  late MockCourseCatalogService courses;
  late FakePreferencesService prefs;
  final alive = <ProviderContainer>[];

  setUp(() {
    courses = MockCourseCatalogService();
    when(courses.listCourses()).thenAnswer((_) async => const [_pianoLesson]);
    prefs = FakePreferencesService({
      InstrumentContext.prefsKey: jsonEncode({
        'context': 'keyboard',
        'choiceOffered': true,
      }),
    });
  });

  Future<ProviderContainer> pump(
    WidgetTester tester, {
    bool guest = false,
    bool drums = true,
    Size size = const Size(1440, 900),
    Widget home = const AppShell(),
    FakeAccountService? account,
    Locale locale = const Locale('en'),
    double textScale = 1,
    GlobalLeaderboardService? rankings,
    List<Override> overrides = const [],
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final catalog = MockCatalogService();
    when(catalog.listSaved()).thenAnswer((_) async => const []);
    when(
      catalog.search(
        query: anyNamed('query'),
        author: anyNamed('author'),
        level: anyNamed('level'),
        filters: anyNamed('filters'),
        limit: anyNamed('limit'),
        offset: anyNamed('offset'),
      ),
    ).thenAnswer(
      (_) async => const CatalogSearchPage(hits: [], nextOffset: 0, total: 0),
    );
    // Out of reach: the page keeps its way to the settings.
    final profiles = MockProfileService();
    when(
      profiles.getPlayerProfile(any),
    ).thenThrow(const AuthException(AuthError.unavailable));
    final uploads = MockScoreUploadService();
    when(uploads.listMyScores()).thenAnswer((_) async => const []);
    final container = ProviderContainer(
      overrides: [
        dailySessionServiceProvider.overrideWithValue(FakeDailySessionServer()),
        ...authOverrides(
          store: guest
              ? FakeTokenStore(guest: true)
              : FakeTokenStore(tokens: _tokens),
          account:
              account ??
              FakeAccountService(account: fakeAccount(handle: 'ada')),
        ),
        preferencesServiceProvider.overrideWithValue(prefs),
        musicDataServiceProvider.overrideWithValue(FakeMusicDataService()),
        playSyncServiceProvider.overrideWithValue(NothingPlayed()),
        drumsEnabledProvider.overrideWith((ref) => ref.watch(_drumsOn)),
        courseCatalogServiceProvider.overrideWithValue(courses),
        catalogServiceProvider.overrideWithValue(catalog),
        scoreUploadServiceProvider.overrideWithValue(uploads),
        soundFontCatalogServiceProvider.overrideWithValue(
          FakeSoundFontCatalogService(),
        ),
        audioServiceProvider.overrideWithValue(RecordingAudioService()),
        midiServiceProvider.overrideWithValue(FakeMidiService()),
        notationEngineProvider.overrideWithValue(FakeNotationEngine()),
        soundFontPreviewServiceProvider.overrideWithValue(
          FakeSoundFontPreviewService(),
        ),
        soundFontSourceProvider.overrideWithValue(FakeSoundFontSource()),
        scoreCatalogProvider.overrideWithValue(const []),
        profileServiceProvider.overrideWithValue(profiles),
        communityInviteEnabledProvider.overrideWithValue(true),
        globalLeaderboardServiceProvider.overrideWithValue(
          rankings ?? serviceWith(null),
        ),
        ...overrides,
      ],
    );
    alive.add(container);
    container.read(_drumsOn.notifier).state = drums;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: localizedApp(home, locale: locale),
      ),
    );
    await _frames(tester);
    return container;
  }

  /// Unmounts the app and drops its providers, so no timer outlives the test.
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    for (final container in alive) {
      container.dispose();
    }
    alive.clear();
    await tester.pump(const Duration(minutes: 1));
  }

  Finder rail(String name) => find.byKey(Key('rail-$name'));
  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await _frames(tester);
  }

  bool current(WidgetTester tester, String name) =>
      tester
          .widget<Semantics>(
            find
                .descendant(of: rail(name), matching: find.byType(Semantics))
                .first,
          )
          .properties
          .selected ??
      false;

  testWidgets('opens on Play, then each entry shows its area, the rail stays', (
    tester,
  ) async {
    await pump(tester);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(current(tester, 'play'), isTrue);

    for (final (name, type) in [
      ('path', LearningPathScreen),
      ('catalogue', ScoreHubScreen),
      ('community', CommunityScreen),
      ('sounds', SoundFontsScreen),
      ('profile', ProfileScreen),
      ('play', HomeScreen),
    ]) {
      await tap(tester, rail(name));
      expect(find.byType(type), findsOneWidget, reason: name);
      expect(find.byType(AreaRail), findsOneWidget, reason: name);
      expect(current(tester, name), isTrue, reason: name);
      // One leaves an area by the rail, not by a back arrow.
      expect(find.byType(BackButton), findsNothing, reason: name);
      expect(find.byKey(const Key('page-back')), findsNothing, reason: name);
    }
    await close(tester);
  });

  testWidgets('the profile: its pages have an arrow back, its rank leads to '
      'the community', (tester) async {
    final container = await pump(
      tester,
      overrides: profileOverrides(
        locale: const Locale('en'),
        preferences: prefs,
      ),
    );
    await tap(tester, rail('profile'));
    expect(find.byKey(const Key('profile-streak')), findsOneWidget);
    expect(find.byKey(const Key('page-back')), findsNothing);

    for (final (key, page) in [
      ('profile-settings', SettingsScreen),
      ('profile-points', PointsScreen),
      ('profile-badges', BadgesScreen),
    ]) {
      await tester.ensureVisible(find.byKey(Key(key)));
      await tap(tester, find.byKey(Key(key)));
      expect(find.byType(page), findsOneWidget);
      expect(find.byType(AreaRail), findsOneWidget, reason: key);
      await tap(tester, find.byKey(const Key('page-back')));
      expect(find.byType(page), findsNothing);
      expect(find.byType(ProfileScreen), findsOneWidget);
    }

    expect(find.text('34th of 212'), findsOneWidget);
    await tap(tester, find.byKey(const Key('global-standing-open')));
    expect(container.read(currentAreaProvider), AppArea.community);
    expect(find.byType(CommunityScreen), findsOneWidget);
    await close(tester);
  });

  testWidgets('a public profile asked from the settings, over the profile, '
      'asks for the date of birth once', (tester) async {
    final profile = MockProfileService();
    when(
      profile.setProfileVisibility(any, dateOfBirth: anyNamed('dateOfBirth')),
    ).thenAnswer(
      (_) async => throw const AuthException(AuthError.failedPrecondition),
    );
    await pump(
      tester,
      overrides: [
        ...profileOverrides(locale: const Locale('en'), preferences: prefs),
        profileServiceProvider.overrideWithValue(profile),
      ],
    );
    await tap(tester, rail('profile'));
    await tap(tester, find.byKey(const Key('profile-settings')));
    await tap(tester, find.byKey(const Key('settings-public-profile')));
    expect(find.byType(BirthDateDialog), findsOneWidget);
    await tap(tester, find.text('Cancel'));
    expect(find.byType(BirthDateDialog), findsNothing);
    verify(profile.setProfileVisibility('public')).called(1);
    await close(tester);
  });

  group('the profile of a phone, which has no entry in the rail,', () {
    const phone = Size(956, 440);
    final back = find.byKey(const Key('page-back'));

    for (final system in [false, true]) {
      testWidgets('leads back to the home it was opened from, by '
          '${system ? 'the system gesture' : 'its arrow'}', (tester) async {
        final container = await pump(
          tester,
          size: phone,
          overrides: profileOverrides(
            locale: const Locale('en'),
            preferences: prefs,
          ),
        );
        await tap(tester, find.byKey(const Key('home-profile')));
        expect(find.byKey(const Key('profile-streak')), findsOneWidget);
        expect(find.byTooltip('Back to home'), findsOneWidget);
        if (system) {
          await tester.binding.handlePopRoute();
          await _frames(tester);
        } else {
          await tap(tester, back);
        }
        expect(container.read(currentAreaProvider), AppArea.play);
        expect(find.byType(ProfileScreen), findsNothing);
        expect(find.byType(HomeScreen), findsOneWidget);
        await close(tester);
      });
    }

    final loading = MockProfileService();
    final states = <String, (FakeAccountService?, List<Override>, Finder)>{
      'loading': (
        null,
        [profileServiceProvider.overrideWithValue(loading)],
        find.byType(CircularProgressIndicator),
      ),
      'failed': (
        null,
        const [],
        find.text('Your profile could not be loaded.'),
      ),
      'without its account yet': (
        FakeAccountService(account: fakeAccount(handle: 'ada'))
          ..getErrors.addAll([
            for (var i = 0; i < 20; i++)
              const AuthException(AuthError.unavailable, 'offline'),
          ]),
        const [],
        find.byKey(const Key('profile-retry')),
      ),
      'unavailable': (
        null,
        [currentUserIdProvider.overrideWithValue(null)],
        find.text("This profile isn't available."),
      ),
    };
    for (final MapEntry(key: name, value: (account, overrides, sign))
        in states.entries) {
      testWidgets('has the arrow at the same place when $name', (tester) async {
        when(
          loading.getPlayerProfile(any),
        ).thenAnswer((_) => Completer<PlayerProfile>().future);
        final container = await pump(
          tester,
          size: phone,
          account: account,
          overrides: overrides,
        );
        container.read(currentAreaProvider.notifier).select(AppArea.profile);
        await _frames(tester);
        expect(sign, findsOneWidget);
        final page = tester.getTopLeft(find.byType(ProfileScreen));
        expect(
          tester.getRect(back),
          (page + const Offset(6, 16)) & const Size.square(44),
        );
        await tap(tester, back);
        expect(container.read(currentAreaProvider), AppArea.play);
        await close(tester);
      });
    }
  });

  testWidgets('the end of a piece leads where the player chose', (
    tester,
  ) async {
    final container = await pump(tester);
    Future<void> go(AfterPiece where) async {
      container.read(nextAfterPieceProvider.notifier).go(where);
      await _frames(tester);
      expect(container.read(nextAfterPieceProvider), isNull);
    }

    await go(AfterPiece.catalogue);
    expect(find.byType(ScoreHubScreen), findsOneWidget);
    await go(AfterPiece.scores);
    expect(find.byType(MyScoresScreen), findsOneWidget);
    expect(current(tester, 'play'), isTrue);
    await go(AfterPiece.home);
    expect(find.byType(MyScoresScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
    await close(tester);
  });

  testWidgets('the system back button returns to Play', (tester) async {
    final container = await pump(tester);
    await tap(tester, rail('catalogue'));
    await tester.binding.handlePopRoute();
    await _frames(tester);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(container.read(currentAreaProvider), AppArea.play);
    await close(tester);
  });

  for (final (from, path) in [
    ('the settings', ['settings-password']),
    ('the ways to sign in', ['settings-connections', 'link-local']),
  ]) {
    testWidgets('the settings keep the rail; adding a password, from $from, '
        'covers it', (tester) async {
      await pump(tester);
      await tap(tester, rail('profile'));
      await tap(tester, find.byKey(const Key('profile-settings')));
      expect(find.byType(SettingsScreen), findsOneWidget);
      for (final key in path) {
        expect(find.byType(AreaRail), findsOneWidget);
        await tap(tester, find.byKey(Key(key)));
      }
      expect(find.byType(SetPasswordScreen), findsOneWidget);
      expect(find.byType(AreaRail), findsNothing);
      await close(tester);
    });
  }

  testWidgets('without drums there is no instrument switch', (tester) async {
    await pump(tester, drums: false);
    expect(rail('instrument'), findsNothing);
    expect(rail('path'), findsOneWidget);
    await close(tester);
  });

  group('Path', () {
    testWidgets('goes with drums that have no lesson, and Path falls back to '
        'Play', (tester) async {
      await pump(tester);
      await tap(tester, rail('path'));
      expect(find.byType(LearningPathScreen), findsOneWidget);

      await tap(
        tester,
        find.descendant(of: rail('instrument'), matching: find.text('Drums')),
      );
      expect(rail('path'), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(current(tester, 'play'), isTrue);
      await close(tester);
    });

    testWidgets('appears for the drums with their first lesson', (
      tester,
    ) async {
      when(
        courses.listCourses(),
      ).thenAnswer((_) async => const [_pianoLesson, _drumLesson]);
      await pump(tester);
      await tap(
        tester,
        find.descendant(of: rail('instrument'), matching: find.text('Drums')),
      );
      expect(rail('path'), findsOneWidget);
      await close(tester);
    });

    testWidgets('stays offline, from the last list received', (tester) async {
      await pump(tester);
      expect(rail('path'), findsOneWidget);
      await close(tester);

      when(courses.listCourses()).thenThrow(StateError('offline'));
      await pump(tester);
      expect(rail('path'), findsOneWidget);
      await close(tester);
    });

    testWidgets('is absent when no list was ever received', (tester) async {
      when(courses.listCourses()).thenThrow(StateError('offline'));
      await pump(tester);
      expect(rail('path'), findsNothing);
      expect(rail('catalogue'), findsOneWidget);
      await close(tester);
    });
  });

  testWidgets('a guest sees every area and is offered to sign in', (
    tester,
  ) async {
    await pump(tester, guest: true);
    expect(
      find.descendant(of: rail('profile'), matching: find.text('Sign in')),
      findsOneWidget,
    );
    for (final name in ['sounds', 'profile']) {
      await tap(tester, rail(name));
      expect(
        find.byKey(const Key('sign-in-invitation')),
        findsOneWidget,
        reason: name,
      );
      await tap(tester, find.byKey(const Key('sign-in-invitation-decline')));
      expect(find.byType(HomeScreen), findsOneWidget, reason: name);
    }
    // The catalogue and the Community area have a version for guests.
    await tap(tester, rail('catalogue'));
    expect(find.byKey(const Key('sign-in-invitation')), findsNothing);
    expect(find.byType(CatalogueGuest), findsOneWidget);
    await tap(tester, rail('community'));
    expect(find.byKey(const Key('sign-in-invitation')), findsNothing);
    expect(find.byType(CommunityScreen), findsOneWidget);
    expect(find.byKey(const Key('community-sign-in')), findsOneWidget);
    expect(find.byType(DiscordInvitation), findsOneWidget);
    // The sign-in page takes the whole window.
    await tap(tester, rail('profile'));
    await tap(tester, find.byKey(const Key('sign-in-invitation-accept')));
    expect(find.byType(AreaRail), findsNothing);
    await close(tester);
  });

  group('a guest who signs in from the shell', () {
    /// The server takes a while, so the splash replaces the shell meanwhile.
    /// Without an [area], from the button of the home, inside the areas.
    Future<ProviderContainer> reach(
      WidgetTester tester,
      String? area, {
      String? handle,
    }) async {
      final container = await pump(
        tester,
        guest: true,
        home: const SessionGate(),
        account: _SlowAccountService(account: fakeAccount(handle: handle)),
        // The home has its own button on a phone only.
        size: area == null ? const Size(956, 440) : const Size(1440, 900),
      );
      await tap(
        tester,
        area == null ? find.byKey(const Key('home-sign-in')) : rail(area),
      );
      await tap(
        tester,
        find.byKey(
          // Some areas have a page for guests, with its own button.
          switch (area) {
            'community' => const Key('community-sign-in'),
            'catalogue' => const Key('hub-sign-in'),
            _ => const Key('sign-in-invitation-accept'),
          },
        ),
      );
      expect(find.byType(SignInInvitationScreen), findsOneWidget);
      expect(find.byType(AreaRail), findsNothing);
      return container;
    }

    Future<void> signIn(WidgetTester tester) async {
      await tester.tap(find.byKey(const Key('invite-google')));
      await tester.pump();
      await tester.pump();
      expect(find.byType(AppShell, skipOffstage: false), findsNothing);
      // The page they signed in on stays until the answer.
      expect(find.byType(SignInInvitationScreen), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await _frames(tester);
      expect(find.byType(SignInInvitationScreen), findsNothing);
    }

    for (final (name, type) in [
      ('community', CommunityScreen),
      ('catalogue', ScoreHubScreen),
    ]) {
      testWidgets('lands on $name, once', (tester) async {
        final container = await reach(tester, name, handle: 'ada');
        await signIn(tester);
        expect(find.byType(type), findsOneWidget);
        expect(current(tester, name), isTrue);
        expect(container.read(wantedAreaProvider), isNull);
        await close(tester);
      });
    }

    testWidgets('is back on Play when that is where they asked', (
      tester,
    ) async {
      await reach(tester, null, handle: 'ada');
      await signIn(tester);
      expect(find.byType(HomeScreen), findsOneWidget);
      await close(tester);
    });

    testWidgets('lands there after choosing a name too', (tester) async {
      final container = await reach(tester, 'community');
      await signIn(tester);
      expect(find.byType(HandleOnboardingScreen), findsOneWidget);
      container
          .read(sessionNotifierProvider.notifier)
          .setAccount(fakeAccount(handle: 'ada'));
      await _frames(tester);
      expect(find.byType(CommunityScreen), findsOneWidget);
      expect(container.read(wantedAreaProvider), isNull);
      await close(tester);
    });

    testWidgets('is back on Play after giving up on the name', (tester) async {
      final container = await reach(tester, 'catalogue');
      await signIn(tester);
      final session = container.read(sessionNotifierProvider.notifier);
      await session.abandonOnboarding();
      await _frames(tester);
      expect(find.byType(EntryScreen), findsOneWidget);
      expect(container.read(wantedAreaProvider), isNull);
      await session.continueAsGuest();
      await _frames(tester);
      expect(current(tester, 'play'), isTrue);
      await close(tester);
    });

    testWidgets('stays where they were after closing the page', (tester) async {
      final container = await reach(tester, 'catalogue', handle: 'ada');
      await tap(tester, find.byKey(const Key('invite-close')));
      expect(find.byType(CatalogueGuest), findsOneWidget);
      expect(container.read(wantedAreaProvider), isNull);
      await close(tester);
    });

    testWidgets('creating an account from the catalogue leads back to it', (
      tester,
    ) async {
      final container = await pump(tester, guest: true);
      await tap(tester, rail('catalogue'));
      await tap(tester, find.byKey(const Key('hub-create-account')));
      expect(find.byType(AreaRail), findsNothing);
      expect(container.read(wantedAreaProvider), AppArea.catalogue);
      await tester.binding.handlePopRoute();
      await _frames(tester);
      expect(find.byType(CatalogueGuest), findsOneWidget);
      expect(container.read(wantedAreaProvider), isNull);
      await close(tester);
    });
  });

  testWidgets('an empty season leads to the catalogue', (tester) async {
    await pump(tester);
    await tap(tester, rail('community'));
    await tap(tester, find.byKey(const Key('community-choose-piece')));
    expect(find.byType(ScoreHubScreen), findsOneWidget);
    expect(current(tester, 'catalogue'), isTrue);
    await close(tester);
  });

  // 800 x 600 is the size the macOS window opens at.
  for (final size in const [
    Size(800, 600),
    Size(1000, 700),
    Size(1079, 700),
    Size(1081, 700),
    Size(1200, 700),
  ]) {
    testWidgets(
      'the Community area holds beside the rail: $size',
      (tester) async {
        for (final locale in AppLocalizations.supportedLocales) {
          for (final scale in [1.0, 1.3]) {
            final reason = '$locale, text x $scale';
            await pump(
              tester,
              size: size,
              locale: locale,
              textScale: scale,
              rankings: serviceWith(drawnSeason),
            );
            // The home is not drawn for this size yet: not what is tested.
            tester.takeException();
            await tap(tester, rail('community'));
            expect(tester.takeException(), isNull, reason: reason);
            final row = find.byType(RankRow, skipOffstage: false).first;
            expect(
              tester.getSize(row).width,
              greaterThanOrEqualTo(380),
              reason: reason,
            );
            await tester.ensureVisible(row);
            await _frames(tester);
            expect(row.hitTestable(), findsOneWidget, reason: reason);
            await close(tester);

            for (final guest in [false, true]) {
              await pump(
                tester,
                size: size,
                locale: locale,
                textScale: scale,
                guest: guest,
              );
              tester.takeException();
              await tap(tester, rail('community'));
              expect(
                tester.takeException(),
                isNull,
                reason: '$reason, guest: $guest',
              );
              await close(tester);
            }
          }
        }
      },
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    );
  }

  group('former entry points', () {
    testWidgets('help and credits, in the settings, keep the rail, which '
        'leaves them', (tester) async {
      await pump(tester);
      for (final (entry, page) in [
        ('settings-help', HelpScreen),
        ('settings-credits', CreditsScreen),
      ]) {
        await tap(tester, rail('profile'));
        await tap(tester, find.byKey(const Key('profile-settings')));
        await tap(tester, find.byKey(Key(entry)));
        expect(find.byType(page), findsOneWidget);
        expect(find.byType(AreaRail), findsOneWidget);
        // The entry of the current area goes back to its start.
        await tap(tester, rail('profile'));
        expect(find.byType(page), findsNothing);
        expect(find.byType(SettingsScreen), findsNothing);
        expect(find.byType(ProfileScreen), findsOneWidget);
      }
      await close(tester);
    });

    testWidgets('a guest has the settings beside the sign-in, and the help '
        'in them', (tester) async {
      await pump(tester, guest: true);
      await tap(tester, rail('settings'));
      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(find.byType(AreaRail), findsOneWidget);
      expect(find.byKey(const Key('settings-language')), findsOneWidget);
      // Once only, however often it is tapped.
      await tap(tester, rail('settings'));
      expect(find.byType(SettingsScreen, skipOffstage: false), findsOneWidget);
      await tap(tester, find.byKey(const Key('settings-help')));
      expect(find.byType(HelpScreen), findsOneWidget);
      await close(tester);
    });

    testWidgets('a player has the settings beside the profile, from every '
        'area', (tester) async {
      await pump(tester);
      for (final area in ['play', 'catalogue', 'sounds', 'profile']) {
        await tap(tester, rail(area));
        await tap(tester, rail('settings'));
        expect(find.byType(SettingsScreen), findsOneWidget, reason: area);
        expect(find.byType(AreaRail), findsOneWidget, reason: area);
      }
      // Opened from the profile first, they are still there once only.
      await tap(tester, rail('profile'));
      await tap(tester, find.byKey(const Key('profile-settings')));
      await tap(tester, rail('settings'));
      expect(find.byType(SettingsScreen, skipOffstage: false), findsOneWidget);
      await close(tester);
    });

    testWidgets('the settings stay in the rail with one instrument, and with '
        'larger texts', (tester) async {
      for (final locale in AppLocalizations.supportedLocales) {
        await pump(
          tester,
          drums: false,
          size: const Size(1024, 768),
          locale: locale,
          textScale: 1.3,
        );
        expect(rail('instrument'), findsNothing);
        expect(
          tester.getRect(rail('profile')).right,
          lessThanOrEqualTo(tester.getRect(rail('settings')).left),
        );
        await tap(tester, rail('settings'));
        expect(find.byType(SettingsScreen), findsOneWidget);
        await close(tester);
      }
    });

    testWidgets('adding a score covers the rail', (tester) async {
      await pump(tester);
      await tap(tester, rail('catalogue'));
      await tap(tester, find.byKey(const Key('hub-add')));
      expect(find.byType(ScoreUploadScreen), findsOneWidget);
      expect(find.byType(AreaRail), findsNothing);
      await close(tester);
    });

    testWidgets('a lesson opened from the home ends on the path', (
      tester,
    ) async {
      when(courses.getCourseManifestJson('l1')).thenAnswer(
        (_) async =>
            '{"schemaVersion": 2, "id": "l1", "title": {"en": "The staff"},'
            ' "blocks": [{"type": "text", "text": {"en": "Five lines."}}]}',
      );
      await pump(tester);
      await tap(tester, find.text('Start'));
      expect(find.text('Five lines.'), findsOneWidget);
      await tap(tester, find.byKey(const Key('lesson-next')));
      await tap(tester, find.byKey(const Key('lesson-celebration-close')));
      expect(find.byType(LessonPlayerScreen), findsNothing);
      expect(find.byType(LearningPathScreen), findsOneWidget);
      expect(current(tester, 'path'), isTrue);
      await close(tester);
    });

    testWidgets('the lesson of the home and those of the path cover the rail', (
      tester,
    ) async {
      await pump(tester);
      await tap(tester, find.text('Start'));
      expect(find.byType(LessonPlayerScreen), findsOneWidget);
      expect(find.byType(AreaRail), findsNothing);
      await close(tester);

      await pump(tester);
      await tap(tester, rail('path'));
      await tap(tester, find.byKey(const Key('path-node-l1')));
      expect(find.byType(LessonPlayerScreen), findsOneWidget);
      expect(find.byType(AreaRail), findsNothing);
      await close(tester);
    });
  });

  testWidgets('a phone has one instrument button and no profile entry', (
    tester,
  ) async {
    // The lowest phone the app meets, too: every entry has to fit.
    await pump(tester, size: const Size(740, 360));
    expect(rail('profile'), findsNothing);
    expect(rail('settings'), findsNothing);
    expect(tester.getSize(rail('sounds')).height, 56);
    await tap(tester, rail('instrument'));
    expect(
      find.descendant(of: rail('instrument'), matching: find.text('Drums')),
      findsOneWidget,
    );
    await close(tester);
  });
}
