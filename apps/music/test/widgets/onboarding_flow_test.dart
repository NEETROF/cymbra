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
import 'package:music/services/connectivity_service.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/main.dart';
import 'package:music/screens/auth/entry_screen.dart';
import 'package:music/screens/home_screen.dart';
import 'package:music/screens/onboarding/first_launch_screen.dart';
import 'package:music/screens/onboarding/onboarding_gate.dart';
import 'package:music/screens/onboarding/sign_in_invitation.dart';
import 'package:music/screens/player_screen.dart';
import 'package:music/services/account_service.dart';
import 'package:music/services/audio_service.dart';
import 'package:music/services/course_catalog_service.dart';
import 'package:music/services/curator_rewards_service.dart';
import 'package:music/services/daily_session_service.dart';
import 'package:music/services/grpc_client.dart';
import 'package:music/services/midi_service.dart';
import 'package:music/services/notation_engine.dart';
import 'package:music/services/oidc_token_source.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/services/score_asset_source.dart';
import 'package:music/services/soundfont_catalog_service.dart';
import 'package:music/services/token_store.dart';
import 'package:music/services/music_data_service.dart';
import 'package:music/services/play_sync_service.dart';
import 'package:music/state/app_locale.dart';
import 'package:music/state/drums_access.dart';
import 'package:music/state/instrument_context.dart';
import 'package:music/state/onboarding_notifier.dart';
import 'package:music/state/performance_scoring.dart';
import 'package:music/state/player_data.dart';
import 'package:music/state/session_notifier.dart';
import 'package:music/widgets/session_summary_modal.dart';
import 'package:music/state/session_state.dart';

import '../support/auth_fakes.dart';
import '../support/course_progress_fake.dart';
import '../support/daily_session_fakes.dart';
import '../support/music_data_fakes.dart';
import '../support/soundfont_fakes.dart';
import '../support/auth_harness.dart';
import '../support/fakes.dart';
import '../support/notation_fakes.dart';
import '../support/prefs_fakes.dart';

final _visible = StateProvider<bool>((_) => true);

ProviderContainer _container({
  required FakePreferencesService prefs,
  Locale device = const Locale('en'),
  FakeTokenStore? store,
  FakeAccountService? account,
}) {
  final container = ProviderContainer(
    overrides: [
      preferencesServiceProvider.overrideWithValue(prefs),
      musicDataServiceProvider.overrideWithValue(FakeMusicDataService()),
      playSyncServiceProvider.overrideWithValue(NothingPlayed()),
      deviceLocaleProvider.overrideWithValue(device),
      tokenStoreProvider.overrideWithValue(store ?? FakeTokenStore()),
      authServiceProvider.overrideWithValue(FakeAuthService()),
      // Keeps the sound-selection step off the real channel (change:
      // add-client-transport-deadlines — a live call would arm a deadline
      // timer the test binding flags as pending).
      soundFontCatalogServiceProvider.overrideWithValue(
        FakeSoundFontCatalogService(),
      ),
      accountServiceProvider.overrideWithValue(account ?? FakeAccountService()),
      oidcTokenSourceProvider.overrideWithValue(FakeOidcTokenSource()),
      connectivityServiceProvider.overrideWithValue(const SteadyNetwork()),
      curatorRewardsServiceProvider.overrideWithValue(
        const FakeCuratorRewardsService(),
      ),
      // The no-account try plays a bundled score through the real player, with
      // the native seams faked.
      drumsEnabledProvider.overrideWith((ref) => ref.watch(_visible)),
      scoreAssetSourceProvider.overrideWithValue(FakeScoreAssetSource()),
      notationEngineProvider.overrideWithValue(FakeNotationEngine()),
      midiServiceProvider.overrideWithValue(FakeMidiService()),
      scoreSourceProvider.overrideWithValue(FakeScoreSource()),
      audioServiceProvider.overrideWithValue(RecordingAudioService()),
      // What the home asks once signed in.
      dailySessionServiceProvider.overrideWithValue(FakeDailySessionServer()),
      courseProgressServiceProvider.overrideWithValue(FakeCourseProgress()),
      // Nothing reaches a real server: its connection would leave a timer.
      cymbraChannelProvider.overrideWith(
        (ref) => throw StateError('no server in this test'),
      ),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

/// A server that takes a while to give the account.
class _SlowAccountService extends FakeAccountService {
  _SlowAccountService({super.account});

  @override
  Future<Account> getAccount() async {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    return super.getAccount();
  }
}

/// The real app wiring in miniature: the locale drives `MaterialApp`, whose home
/// is the first-run gate.
class _App extends ConsumerWidget {
  const _App();

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp(
    locale: ref.watch(appLocaleProvider),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const OnboardingGate(),
  );
}

Future<void> _pump(
  WidgetTester tester,
  ProviderContainer container, {
  Size size = const Size(1400, 900),
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const _App()),
  );
  await tester.pumpAndSettle();
}

/// Pumps a fixed number of frames. The player drives a continuous ticker, so
/// once it is on screen the tree never "settles".
Future<void> _frames(WidgetTester tester, [int count = 10]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Taps the element whose key is [key], then lets the page settle.
Future<void> _tap(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

/// The library warms providers that own timers, cancelled on container dispose —
/// which the binding checks before tear-downs run.
Future<void> _leave(WidgetTester tester, ProviderContainer container) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump();
  container.dispose();
}

/// Opens Ode to Joy and plays a finished run, down to the closed summary.
Future<void> _finishRun(
  WidgetTester tester,
  ProviderContainer container,
) async {
  await tester.tap(
    find.byKey(
      const Key('first-piece-catalog-01a2a827-6782-71a3-8fa4-37b4e780d276'),
    ),
  );
  // The player runs a ticker, so the tree never "settles" — pump frames.
  await _frames(tester, 20);
  expect(find.byType(PlayerScreen), findsOneWidget);
  expect(
    container.read(sessionNotifierProvider),
    isA<SessionUnauthenticated>(),
  );

  // Close the pre-play setup, then play a scored run to its summary.
  await tester.tap(find.byIcon(Icons.close));
  await _frames(tester);
  container.read(performanceScorerProvider.notifier)
    ..startRun(
      pieceId: '01a2a827-6782-71a3-8fa4-37b4e780d276',
      title: 'Ode to Joy',
      hands: 'both',
      speed: 1,
      notes: const <TimedNote>[],
    )
    ..finishRun((emission: 1000, heard: 1000), waitMode: false);
  await _frames(tester, 20);
  expect(find.byType(SessionSummaryPage), findsOneWidget);
  await tester.tap(find.byTooltip('Close the summary'));
  await _frames(tester, 30);
}

const _question = 'What do you want to play?';
const _pieces = 'Choose your first piece';

void main() {
  testWidgets('the first page speaks the language of the device', (
    tester,
  ) async {
    final container = _container(
      prefs: FakePreferencesService(),
      device: const Locale('fr'),
    );
    await _pump(tester, container);

    expect(find.byType(FirstLaunchScreen), findsOneWidget);
    expect(find.byType(EntryScreen), findsNothing);
    expect(find.text('Que veux-tu jouer ?'), findsOneWidget);
  });

  testWidgets('another language applies at once, here and on the next page', (
    tester,
  ) async {
    final prefs = FakePreferencesService();
    final container = _container(prefs: prefs);
    await _pump(tester, container);

    await tester.tap(find.text('Italiano'));
    await tester.pumpAndSettle();
    expect(find.text('Cosa vuoi suonare?'), findsOneWidget);
    expect(prefs.store[AppLocale.prefsKey], 'it');

    await _tap(tester, 'first-launch-piano');
    expect(find.text('Scegli il tuo primo brano'), findsOneWidget);
  });

  testWidgets('piano or drums: three pieces each, and the home will not ask '
      'again', (tester) async {
    final container = _container(prefs: FakePreferencesService());
    await _pump(tester, container);

    await _tap(tester, 'first-launch-drums');
    for (final id in [
      'catalog-01a2ccfe-153b-7461-975c-8a0ac40a747f',
      'catalog-01a2ccfe-1540-77c1-b1bd-c03f2c72a4e6',
      'catalog-01a2ccfe-1515-7250-a952-a273610903b9',
    ]) {
      expect(find.byKey(Key('first-piece-$id')), findsOneWidget);
    }
    expect(find.text('8 bars, open hi-hat'), findsOneWidget);
    expect(
      container.read(instrumentContextProvider),
      isA<InstrumentContextState>()
          .having((s) => s.context, 'context', AppInstrument.drums)
          .having((s) => s.choiceOffered, 'choiceOffered', isTrue),
    );

    // Back to the question, with the arrow or with the system gesture.
    await _tap(tester, 'first-launch-back');
    expect(find.text(_question), findsOneWidget);
    await _tap(tester, 'first-launch-piano');
    for (final id in [
      'catalog-01a2a827-6782-71a3-8fa4-37b4e780d276',
      'catalog-01a2ccfe-14b5-76a1-a2f2-3642cd916fce',
      'catalog-01a2a826-90f6-75a3-b0e8-e16f0bbcf6f3',
    ]) {
      expect(find.byKey(Key('first-piece-$id')), findsOneWidget);
    }
    expect(
      container.read(instrumentContextProvider).context,
      AppInstrument.keyboard,
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(_question), findsOneWidget);
  });

  testWidgets('without drums the piano pieces come first, and stay when drums '
      'appear', (tester) async {
    final container = _container(prefs: FakePreferencesService());
    container.read(_visible.notifier).state = false;
    await _pump(tester, container);

    expect(find.text(_pieces), findsOneWidget);
    expect(find.byKey(const Key('first-launch-back')), findsNothing);
    // The first page keeps the language and the way to an existing account.
    expect(find.text('English'), findsOneWidget);
    expect(find.byKey(const Key('first-launch-sign-in')), findsOneWidget);

    container.read(_visible.notifier).state = true;
    await tester.pumpAndSettle();
    expect(find.text(_pieces), findsOneWidget);
    expect(find.text(_question), findsNothing);
    // Nothing was asked, so the home may still tell about the drums.
    await _tap(tester, 'first-launch-skip');
    expect(find.byKey(const Key('drums-offer')), findsOneWidget);
    await _leave(tester, container);
  });

  for (final piecesPage in [false, true]) {
    testWidgets('skipping from the ${piecesPage ? 'second' : 'first'} page '
        'opens the app as a guest', (tester) async {
      final prefs = FakePreferencesService();
      final container = _container(prefs: prefs);
      await _pump(tester, container);
      if (piecesPage) await _tap(tester, 'first-launch-piano');

      await _tap(tester, 'first-launch-skip');

      expect(find.byType(FirstLaunchScreen), findsNothing);
      expect(find.byType(EntryScreen), findsNothing);
      expect(container.read(sessionNotifierProvider), isA<SessionGuest>());
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(prefs.store[Onboarding.welcomePrefsKey], 'true');
      // The question was asked once, here: the home does not ask again.
      expect(find.byKey(const Key('drums-offer')), findsNothing);
      expect(
        container.read(instrumentContextProvider).context,
        AppInstrument.keyboard,
      );
      await _leave(tester, container);
    });
  }

  testWidgets('leaving sign-in returns to the page it was opened from', (
    tester,
  ) async {
    final prefs = FakePreferencesService();
    final container = _container(prefs: prefs);
    await _pump(tester, container);

    await _tap(tester, 'first-launch-sign-in');
    expect(find.byType(SignInInvitationScreen), findsOneWidget);
    expect(find.text('Find your pieces everywhere'), findsOneWidget);
    await _tap(tester, 'invite-close');

    expect(find.text(_question), findsOneWidget);
    expect(
      container.read(sessionNotifierProvider),
      isA<SessionUnauthenticated>(),
    );
    expect(prefs.store[Onboarding.welcomePrefsKey], isNull);
  });

  testWidgets('signing in ends the first launch', (tester) async {
    final prefs = FakePreferencesService();
    final container = _container(
      prefs: prefs,
      // A brand-new account: the handle gate follows, not the first launch.
      account: FakeAccountService(account: fakeAccount(handle: null)),
    );
    await _pump(tester, container);

    await _tap(tester, 'first-launch-sign-in');
    await tester.tap(find.byKey(const Key('invite-google')));
    await _frames(tester, 20);

    expect(container.read(canUseOnlineServicesProvider), isTrue);
    expect(find.byType(FirstLaunchScreen), findsNothing);
    expect(find.byType(EntryScreen), findsNothing);
    expect(prefs.store[Onboarding.welcomePrefsKey], 'true');

    // A signed-in session starts account-scoped calls whose transport deadlines
    // arm timers; let them run out before unmounting, or the binding reports
    // them as pending once the tree is gone.
    await tester.pump(const Duration(minutes: 1));
    await _leave(tester, container);
  });

  testWidgets('a player who already has an account is not asked again', (
    tester,
  ) async {
    final container = _container(
      prefs: FakePreferencesService(),
      account: _SlowAccountService(account: fakeAccount(handle: 'ada')),
    );
    await _pump(tester, container);

    await _tap(tester, 'first-launch-sign-in');
    await tester.tap(find.byKey(const Key('invite-google')));
    await tester.pump();
    await tester.pump();
    // The splash takes the place of the first launch until the answer.
    expect(find.byType(FirstLaunchScreen, skipOffstage: false), findsNothing);
    await _frames(tester, 40);

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byKey(const Key('drums-offer')), findsNothing);
    expect(container.read(instrumentContextProvider).choiceOffered, isTrue);
    await tester.pump(const Duration(minutes: 1));
    await _leave(tester, container);
  });

  testWidgets('the shipped CymbraApp opens on the first launch', (
    tester,
  ) async {
    // Guards what the (slow, CI-only) integration test drives: the *shipped*
    // root widget — gate, coach layer and all — not the gate in isolation.
    tester.view
      ..physicalSize = const Size(1400, 900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = _container(prefs: FakePreferencesService());

    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const CymbraApp()),
    );
    await tester.pumpAndSettle();

    expect(find.byType(FirstLaunchScreen), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
  });

  for (final (who, prefs) in [
    ('a player who finished the former welcome', 'true'),
    ('a guest from before', null),
  ]) {
    testWidgets('$who does not see the first launch', (tester) async {
      final container = _container(
        prefs: FakePreferencesService({Onboarding.welcomePrefsKey: ?prefs}),
        store: FakeTokenStore(guest: true),
      );
      await _pump(tester, container);

      expect(find.byType(FirstLaunchScreen), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
      await _leave(tester, container);
    });
  }

  testWidgets('leaving a piece before its end asks for nothing', (
    tester,
  ) async {
    final container = _container(prefs: FakePreferencesService());
    await _pump(tester, container);
    await _tap(tester, 'first-launch-piano');

    await tester.tap(
      find.byKey(
        const Key('first-piece-catalog-01a2a827-6782-71a3-8fa4-37b4e780d276'),
      ),
    );
    await _frames(tester, 20);
    await tester.tap(find.byIcon(Icons.close));
    await _frames(tester);
    await tester.tap(find.byTooltip('Back to library'));
    await _frames(tester, 20);

    expect(find.byType(FirstRunInvitationScreen), findsNothing);
    expect(find.text(_pieces), findsOneWidget);
  });

  testWidgets('after the first finished run an account is offered once; later '
      'opens the app as a guest', (tester) async {
    final prefs = FakePreferencesService();
    final container = _container(prefs: prefs);
    await _pump(tester, container);
    await _tap(tester, 'first-launch-piano');
    await _finishRun(tester, container);

    expect(find.byType(FirstRunInvitationScreen), findsOneWidget);
    expect(find.text('Keep your next scores'), findsOneWidget);

    await tester.tap(find.byKey(const Key('invite-guest')));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(container.read(sessionNotifierProvider), isA<SessionGuest>());
    expect(prefs.store[Onboarding.welcomePrefsKey], 'true');
    await _leave(tester, container);
  });

  testWidgets('accepting the account ends the first launch', (tester) async {
    final prefs = FakePreferencesService();
    final container = _container(
      prefs: prefs,
      account: FakeAccountService(account: fakeAccount(handle: null)),
    );
    await _pump(tester, container);
    await _tap(tester, 'first-launch-piano');
    await _finishRun(tester, container);

    await tester.tap(find.byKey(const Key('invite-google')));
    await _frames(tester, 20);
    expect(find.byType(FirstLaunchScreen), findsNothing);
    expect(prefs.store[Onboarding.welcomePrefsKey], 'true');
    await tester.pump(const Duration(minutes: 1));
    await _leave(tester, container);
  });

  // Small phone, drawn phone, small tablet, a low desktop window.
  for (final size in const [
    Size(667, 375),
    Size(956, 440),
    Size(1024, 768),
    Size(1100, 600),
  ]) {
    for (final language in ['en', 'fr', 'es', 'it']) {
      testWidgets('nothing overflows: $size, $language, large text', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        for (final drums in [true, false]) {
          final container = _container(
            prefs: FakePreferencesService(),
            device: Locale(language),
          );
          container.read(_visible.notifier).state = drums;
          await _pump(tester, container, size: size);
          expect(tester.takeException(), isNull);
          if (drums) await _tap(tester, 'first-launch-drums');
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        }
      });
    }
  }
}
