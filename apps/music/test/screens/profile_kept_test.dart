import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/screens/profile_screen.dart';
import 'package:music/services/play_sync_service.dart';
import 'package:music/services/profile_service.dart';
import 'package:music/state/instrument_context.dart';
import 'package:music/state/kept_profile_store.dart';
import 'package:music/state/play_activity.dart';
import 'package:music/state/play_sync_notifier.dart';
import 'package:music/state/session_notifier.dart';
import 'package:music/state/session_state.dart';
import 'package:music/state/sync_line.dart';
import 'package:music/state/sync_retry.dart';
import 'package:music/widgets/play_heatmap.dart';

import '../support/music_data_fakes.dart';
import '../support/prefs_fakes.dart';
import '../support/profile_fixture.dart';
import '../support/profile_scope.dart';
import '../support/session_fakes.dart';

/// A network turned on and off by the test.
class _Network extends SteadyNetwork {
  _Network({required this.on});
  bool on;
  final _changes = StreamController<bool>.broadcast();

  void turn({required bool on}) {
    this.on = on;
    _changes.add(on);
  }

  @override
  Future<bool> isOnline() async => on;
  @override
  Stream<bool> get onlineStatus => _changes.stream;
}

/// A server that answers only when it is [up].
class _Server extends Fake implements ProfileService, PlaySyncService {
  bool up = false;
  int asked = 0;
  String name = 'Camille';

  @override
  Future<PlayerProfile> getPlayerProfile(String userId) async {
    asked++;
    if (!up) throw Exception('no answer');
    return PlayerProfile(
      userId: userId,
      handle: 'camille',
      displayName: name,
      visibility: 'private',
    );
  }

  @override
  Future<PlayActivity> getPlayActivity(String userId) async =>
      up ? drawnActivity() : throw Exception('no answer');
}

/// A timer that only ends when told to.
class _Timer implements PlayRetryScheduler {
  void Function()? _action;

  @override
  void schedule(Duration delay, void Function() action) => _action = action;
  @override
  void cancel() => _action = null;

  void over() {
    final action = _action;
    _action = null;
    action?.call();
  }
}

void main() {
  final key = KeptProfileStore.keyOf('me');
  final yesterday = DateTime(2026, 12, 9, 18, 40);
  late _Network network;
  late _Server server;
  late FakePreferencesService prefs;
  late _Timer scheduler;
  late int waiting;

  setUp(() {
    server = _Server();
    prefs = FakePreferencesService({key: drawnKept(yesterday).encode()});
    scheduler = _Timer();
    waiting = 0;
  });

  Future<ProviderContainer> open(
    WidgetTester tester, {
    required bool online,
    SessionState session = const SessionState.guest(),
    Size size = drawnDesktop,
  }) {
    network = _Network(on: online);
    return pumpProfilePage(
      tester,
      const ProfileScreen(),
      size: size,
      overrides: [
        ...profileOverrides(
          locale: const Locale('en'),
          preferences: prefs,
          connectivity: network,
          rewards: online ? null : FakeRewardsService(null),
          achievements: online ? null : FakeAchievementsService(null),
          bare: true,
        ),
        sessionNotifierProvider.overrideWith(() => FixedSession(session)),
        unsentCountProvider.overrideWith((ref) => waiting),
        profileServiceProvider.overrideWithValue(server),
        playSyncServiceProvider.overrideWithValue(server),
        retrySchedulerFactoryProvider.overrideWithValue(() => scheduler),
      ],
    );
  }

  const offline = 'Offline';
  final from = find.textContaining(
    RegExp(r'^Your profile from yesterday, 6:40\sPM$'),
  );

  for (final size in [drawnPhone, drawnDesktop]) {
    testWidgets('without network the last profile is shown, $size', (
      tester,
    ) async {
      await open(tester, online: false, size: size);
      expect(find.text(offline), findsOneWidget);
      expect(from, findsOneWidget);
      expect(find.text('Camille'), findsOneWidget);
      expect(find.text('Level 3'), findsOneWidget);
      expect(find.text('140 points'), findsOneWidget);
      expect(find.byKey(const Key('next-badge-regular')), findsOneWidget);
      expect(find.byType(PlayHeatmap), findsOneWidget);
    });
  }

  testWidgets('what waits is told with the date, and privacy is not for now', (
    tester,
  ) async {
    waiting = 3;
    await open(tester, online: false);
    expect(find.text(offline), findsNothing);
    expect(from, findsOneWidget);
    final button = tester.widget<ElevatedButton>(
      find.descendant(
        of: find.byKey(const Key('profile-visibility')),
        matching: find.bySubtype<ElevatedButton>(),
      ),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('started without network, before the account is known', (
    tester,
  ) async {
    const session = SessionState.authenticated(knownUserId: 'me');
    await open(tester, online: false, session: session);
    expect(from, findsOneWidget);
    prefs.store.remove(key);
    await tester.pumpWidget(const SizedBox());
    await open(tester, online: false, session: session);
    expect(from, findsNothing);
    expect(find.byKey(const Key('profile-visibility')), findsNothing);
  });

  testWidgets('never read here, the message stays', (tester) async {
    prefs.store.remove(key);
    await open(tester, online: false);
    expect(from, findsNothing);
    expect(find.text('Camille'), findsNothing);
  });

  testWidgets('the network returns: the profile is read again by itself', (
    tester,
  ) async {
    await open(tester, online: false);
    network.turn(on: true);
    await tester.pumpAndSettle();
    scheduler.over();
    await tester.pumpAndSettle();
    // The server does not answer yet: nothing moves.
    expect(from, findsOneWidget);
    server
      ..up = true
      ..name = 'Camille B.';
    scheduler.over();
    await tester.pumpAndSettle();
    expect(find.text('Camille B.'), findsOneWidget);
    expect(from, findsNothing);
  });

  testWidgets('a server that never answers ends with the message', (
    tester,
  ) async {
    await open(tester, online: false);
    final before = server.asked;
    network.turn(on: true);
    await tester.pumpAndSettle();
    for (var i = 0; i < 8; i++) {
      scheduler.over();
      await tester.pumpAndSettle();
    }
    expect(from, findsNothing);
    expect(find.text('Camille'), findsNothing);
    expect(server.asked - before, 4);
  });

  testWidgets('with a network a profile is kept each time it is read', (
    tester,
  ) async {
    prefs.store.remove(key);
    server.up = true;
    await open(tester, online: true);
    expect(find.text(offline), findsNothing);
    final kept = KeptProfile.decode(prefs.store[key]!);
    expect(kept.savedAt, drawnNow);
    expect(kept.encode(), drawnKept(drawnNow).encode());
  });

  testWidgets('with a network that fails nothing replaces what is kept', (
    tester,
  ) async {
    final before = prefs.store[key];
    await open(tester, online: true);
    expect(from, findsNothing);
    expect(prefs.store[key], before);
  });

  test('what is kept is read back the same', () {
    final kept = drawnKept(yesterday);
    final back = KeptProfile.decode(kept.encode());
    expect(back.encode(), kept.encode());
    expect(back.standing?.own?.rank, 34);
    expect(back.instrument, AppInstrument.keyboard);
    final bare = KeptProfile(savedAt: yesterday, profile: drawnProfile);
    expect(KeptProfile.decode(bare.encode()).encode(), bare.encode());
  });

  test('something else in its place is as if there were none', () async {
    final store = KeptProfileStore(FakePreferencesService({key: '{"at": 1}'}));
    expect(await store.read('me'), isNull);
  });
}
