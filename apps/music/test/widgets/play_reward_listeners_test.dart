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
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:music/screens/badges_screen.dart';
import 'package:music/screens/points_screen.dart';
import 'package:music/services/achievements_service.dart';
import 'package:music/services/audio_service.dart';
import 'package:music/services/curator_rewards_service.dart';
import 'package:music/services/leaderboard_service.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/state/leaderboard.dart';
import 'package:music/state/music_data_epoch.dart';
import 'package:music/state/play_reward_cue.dart';
import 'package:music/state/player_data.dart';
import 'package:music/state/player_notifier.dart';
import 'package:music/state/play_sync_notifier.dart';
import 'package:music/state/post_play_rating_notifier.dart';
import 'package:music/state/run_announcements.dart';
import 'package:music/state/session_notifier.dart';
import 'package:music/widgets/mistake_replay.dart';
import 'package:music/widgets/play_reward_listeners.dart';
import 'package:music/widgets/session_summary_modal.dart';

import '../support/localized.dart';
import '../support/prefs_fakes.dart';
import '../support/run_fixtures.dart';
import 'play_reward_listeners_test.mocks.dart';

final _badge = find.byKey(const Key('badge-announcement'));
final _level = find.byKey(const Key('level-announcement'));

CuratorRewardsView _standing(int level) => CuratorRewardsView(
  lifetimePoints: level * 100,
  spendableBalance: level * 100,
  level: level,
  levelFloor: level * 100,
  nextLevelAt: (level + 1) * 100,
  totalRatings: 0,
  coverageContribution: 0,
  alignmentRate: 0,
  badges: const [],
  recent: const [],
);

/// The three steps of one series, [earned] of them obtained.
List<AchievementBadgeView> _ladder(int earned) => [
  for (final (i, threshold) in const [10, 100, 500].indexed)
    AchievementBadgeView(
      key: 'virtuoso_${i + 1}',
      family: 'play',
      metric: 'runs_90',
      threshold: threshold,
      track: 'virtuoso',
      tier: i + 1,
      earned: i < earned,
      label: {'en': 'Virtuoso ${'I' * (i + 1)}'},
      description: {'en': 'You played $threshold times above 90%.'},
    ),
];

/// A notifier to override: only its count of runs still to send matters.
class _Outbox extends PlaySyncNotifier {
  @override
  int build() => 1;

  void deliver() => state = 0;
}

/// A notifier to override: only whether it plays matters.
class _Player extends Player {
  @override
  PlayerData build() => const PlayerData(
    notes: [],
    songEndMs: 4000,
    bpm: 120,
    beats: 4,
    beatType: 4,
    keyFifths: 0,
  );

  void put(PlayerData Function(PlayerData data) change) =>
      state = change(state);
}

@GenerateNiceMocks([
  MockSpec<CuratorRewardsService>(),
  MockSpec<AchievementsService>(),
  MockSpec<LeaderboardService>(),
  MockSpec<AudioService>(),
])
void main() {
  late int level;
  late int badges;
  late bool offline;
  late bool signedIn;
  late MockAchievementsService achievements;

  setUp(() {
    level = 1;
    badges = 0;
    offline = false;
    signedIn = true;
  });

  Future<ProviderContainer> mount(WidgetTester tester, Widget home) async {
    tester.view
      ..physicalSize = const Size(1440, 900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final rewards = MockCuratorRewardsService();
    when(rewards.getRewards()).thenAnswer((_) async {
      if (offline) throw StateError('offline');
      return _standing(level);
    });
    achievements = MockAchievementsService();
    when(
      achievements.getAchievements(),
    ).thenAnswer((_) async => _ladder(badges));
    final boards = MockLeaderboardService();
    when(
      boards.getLeaderboard(
        scoreId: anyNamed('scoreId'),
        mode: anyNamed('mode'),
      ),
    ).thenAnswer((_) async => Leaderboard.empty);
    final container = ProviderContainer(
      overrides: [
        canUseOnlineServicesProvider.overrideWithValue(signedIn),
        curatorRewardsServiceProvider.overrideWithValue(rewards),
        achievementsServiceProvider.overrideWithValue(achievements),
        leaderboardServiceProvider.overrideWithValue(boards),
        audioServiceProvider.overrideWithValue(MockAudioService()),
        preferencesServiceProvider.overrideWithValue(FakePreferencesService()),
        playSyncNotifierProvider.overrideWith(_Outbox.new),
        playerProvider.overrideWith(_Player.new),
        postPlayRatingEligibleProvider.overrideWithValue(false),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: localizedApp(home),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  Future<ProviderContainer> player(WidgetTester tester) => mount(
    tester,
    const Scaffold(body: PlayRewardListeners(child: Text('p'))),
  );

  Future<ProviderContainer> summary(WidgetTester tester) async {
    final run = pianoRun(PianoRun.passage);
    final container = await mount(
      tester,
      Scaffold(
        body: PlayRewardListeners(
          child: Builder(
            builder: (context) => TextButton(
              onPressed: () =>
                  showSessionSummary(context, run.result, score: run.score),
              child: const Text('go'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    // The page is up; its two seconds have hardly begun.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    return container;
  }

  /// What the server says once the run has reached it.
  Future<void> deliver(
    WidgetTester tester,
    ProviderContainer container, {
    int? toLevel,
    int? toBadges,
  }) async {
    level = toLevel ?? level;
    badges = toBadges ?? badges;
    (container.read(playSyncNotifierProvider.notifier) as _Outbox).deliver();
    container.read(playRewardCueProvider.notifier)
      ..arm('s1')
      ..report('s1', 12);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  Future<void> carryOn(WidgetTester tester) async {
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
  }

  group('over the player', () {
    testWidgets('a level reached by playing is announced', (tester) async {
      final c = await player(tester);
      await deliver(tester, c, toLevel: 2);
      await tester.pumpAndSettle();
      expect(_level, findsOneWidget);
      expect(find.text('Level 2'), findsOneWidget);
      expect(find.textContaining('200 points earned'), findsOneWidget);
      await carryOn(tester);
      expect(_level, findsNothing);
      expect(c.read(runAnnouncementsProvider), isEmpty);
    });

    testWidgets('a level leads to the page of the points', (tester) async {
      final c = await player(tester);
      await deliver(tester, c, toLevel: 2);
      await tester.pumpAndSettle();
      await tester.tap(find.text('See my points'));
      await tester.pumpAndSettle();
      expect(find.byType(PointsScreen), findsOneWidget);
    });

    testWidgets('without an account, no badge is asked for', (tester) async {
      signedIn = false;
      await player(tester);
      verifyNever(achievements.getAchievements());
    });

    testWidgets('a badge says what it is for, and the next step', (
      tester,
    ) async {
      final c = await player(tester);
      await deliver(tester, c, toBadges: 1);
      await tester.pumpAndSettle();
      expect(_badge, findsOneWidget);
      expect(find.text('Virtuoso I'), findsOneWidget);
      expect(
        find.text('You played 10 times above 90%. Next step: 100.'),
        findsOneWidget,
      );
    });

    testWidgets('two steps of a series at once make one announcement', (
      tester,
    ) async {
      final c = await player(tester);
      await deliver(tester, c, toBadges: 2);
      await tester.pumpAndSettle();
      expect(find.text('Virtuoso II'), findsOneWidget);
      await carryOn(tester);
      expect(_badge, findsNothing);
    });

    testWidgets('the last step has no next one', (tester) async {
      badges = 2;
      final c = await player(tester);
      await deliver(tester, c, toBadges: 3);
      await tester.pumpAndSettle();
      expect(find.text('Virtuoso III'), findsOneWidget);
      expect(find.textContaining('Next step'), findsNothing);
    });

    testWidgets('nothing new announces nothing', (tester) async {
      final c = await player(tester);
      await deliver(tester, c);
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
    });

    for (final (name, change) in [
      ('a piece that plays', (PlayerData d) => d.copyWith(isPlaying: true)),
      (
        'the countdown',
        (PlayerData d) => d.copyWith(isPlaying: true, countdownMs: 3000),
      ),
      (
        'a piece that waits for its first note',
        (PlayerData d) => d.copyWith(armed: true),
      ),
    ]) {
      testWidgets('$name is not interrupted', (tester) async {
        final c = await player(tester);
        final notifier = c.read(playerProvider.notifier) as _Player;
        notifier.put(change);
        await deliver(tester, c, toLevel: 2);
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsNothing);
        // Nothing is lost: it comes at the next pause.
        notifier.put(
          (d) => d.copyWith(isPlaying: false, armed: false, countdownMs: 0),
        );
        await tester.pumpAndSettle();
        expect(_level, findsOneWidget);
      });
    }

    testWidgets('the next one comes back from the page of the badges', (
      tester,
    ) async {
      final c = await player(tester);
      await deliver(tester, c, toBadges: 1);
      await deliver(tester, c, toLevel: 2);
      c.read(playRewardCueProvider.notifier)
        ..arm('s2')
        ..report('s2', 1);
      await tester.pumpAndSettle();
      expect(_badge, findsOneWidget);
      await tester.tap(find.text('See my badges'));
      await tester.pumpAndSettle();
      expect(find.byType(BadgesScreen), findsOneWidget);
      expect(_badge, findsNothing);
      expect(_level, findsNothing);
      // Nothing but the page on top changes.
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
      expect(_level, findsOneWidget);
    });

    testWidgets('large text fits in the window', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final c = await player(tester);
      tester.view.physicalSize = const Size(740, 360);
      await deliver(tester, c, toBadges: 1);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Continue').hitTestable(), findsOneWidget);
      expect(find.text('See my badges').hitTestable(), findsOneWidget);
    });

    testWidgets('a first load is never mistaken for a level', (tester) async {
      offline = true;
      final c = await player(tester);
      offline = false;
      await deliver(tester, c, toLevel: 5);
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
    });
  });

  group('after a scored run', () {
    testWidgets('the score is seen for two seconds first', (tester) async {
      final c = await summary(tester);
      await deliver(tester, c, toLevel: 2);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('91%'), findsOneWidget);
      expect(find.byType(Dialog), findsNothing);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      expect(_level, findsOneWidget);
    });

    testWidgets('one announcement at a time, in the order they came', (
      tester,
    ) async {
      final c = await summary(tester);
      await deliver(tester, c, toBadges: 1);
      await deliver(tester, c, toLevel: 2);
      c.read(playRewardCueProvider.notifier)
        ..arm('s2')
        ..report('s2', 1);
      await tester.pump(const Duration(milliseconds: 50));
      final order = [
        for (final a in c.read(runAnnouncementsProvider)) a.runtimeType,
      ];
      expect(order, [BadgeAnnouncement, LevelAnnouncement]);
      await tester.pump(kAnnouncementDelay);
      await tester.pumpAndSettle();
      expect(_badge, findsOneWidget);
      expect(_level, findsNothing);
      await carryOn(tester);
      expect(_badge, findsNothing);
      expect(_level, findsOneWidget);
      await carryOn(tester);
      expect(find.byType(Dialog), findsNothing);
      expect(find.byType(SessionSummaryPage), findsOneWidget);
    });

    testWidgets('what was erased meanwhile is not announced', (tester) async {
      final c = await summary(tester);
      await deliver(tester, c, toLevel: 2);
      expect(c.read(runAnnouncementsProvider), hasLength(1));
      level = 0;
      c.read(musicDataEpochProvider.notifier).bump();
      await tester.pump(kAnnouncementDelay);
      await tester.pumpAndSettle();
      expect(c.read(runAnnouncementsProvider), isEmpty);
      expect(find.byType(Dialog), findsNothing);
    });

    testWidgets('the review is not interrupted', (tester) async {
      final c = await summary(tester);
      await tester.tap(find.text('Hear my playing'));
      await tester.pumpAndSettle();
      await deliver(tester, c, toLevel: 2);
      await tester.pump(kAnnouncementDelay);
      await tester.pumpAndSettle();
      expect(find.byType(MistakeReviewPage), findsOneWidget);
      expect(find.byType(Dialog), findsNothing);
      await tester.tap(find.byTooltip('Back to the summary'));
      await tester.pumpAndSettle();
      expect(_level, findsOneWidget);
    });
  });
}
