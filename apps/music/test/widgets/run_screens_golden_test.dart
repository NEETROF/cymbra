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

@Tags(['golden'])
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:music/services/achievements_service.dart';
import 'package:music/services/audio_service.dart';
import 'package:music/services/connectivity_service.dart';
import 'package:music/services/curator_rewards_service.dart';
import 'package:music/services/leaderboard_service.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/services/token_store.dart';
import 'package:music/state/leaderboard.dart';
import 'package:music/state/play_reward_cue.dart';
import 'package:music/state/post_play_rating_core.dart';
import 'package:music/state/post_play_rating_notifier.dart';
import 'package:music/state/run_announcements.dart';
import 'package:music/state/run_review.dart';
import 'package:music/theme/redesign_theme.dart';
import 'package:music/widgets/mistake_replay.dart';
import 'package:music/widgets/play_reward_listeners.dart';
import 'package:music/widgets/post_play_rating.dart';
import 'package:music/widgets/session_summary_modal.dart';

import '../support/auth_fakes.dart';
import '../support/localized.dart';
import '../support/prefs_fakes.dart';
import '../support/run_fixtures.dart';
import '../support/step_fixtures.dart';
import 'run_screens_golden_test.mocks.dart';

/// The end-of-piece screens in the states of the drawings, to put side by side
/// with `design/music/project/Refonte-<name>-*`.
///
/// `flutter test --tags golden --update-goldens test/widgets/run_screens_golden_test.dart`
/// refreshes the images kept in the repository; with
/// `--dart-define=ALL_STATES=true` it writes every state, format and theme.
const _all = bool.fromEnvironment('ALL_STATES');

/// Trivial value: the rating as the server left it.
class _Rating extends PostPlayRating {
  _Rating(this._data);

  final PostPlayRatingData _data;

  @override
  Future<PostPlayRatingData> build() async => _data;
}

typedef _State = ({
  String name,
  Widget Function() page,
  Future<void> Function(BuildContext context)? window,
  bool rated,
});

_State _summary(
  String name,
  RunReview Function() run, {
  Future<void> Function(BuildContext context)? window,
  bool rated = false,
}) => (
  name: name,
  page: () {
    final review = run();
    return SessionSummaryPage(result: review.result, score: review.score);
  },
  window: window,
  rated: rated,
);

_State _step(String name, StepRun kind) => (
  name: name,
  page: () {
    final (:run, :step) = stepRun(kind);
    return SessionSummaryPage(
      result: run.result,
      score: run.score,
      count: step.step.run,
      step: step,
    );
  },
  window: null,
  rated: false,
);

_State _review(String name, RunReview Function() run) => (
  name: name,
  page: () {
    final review = run();
    return MistakeReviewPage(review: review, passage: review.passage);
  },
  window: null,
  rated: false,
);

const _badge = AchievementBadgeView(
  key: 'virtuoso_1',
  family: 'play',
  metric: 'runs_90',
  threshold: 10,
  track: 'virtuoso',
  tier: 1,
  earned: true,
  label: {'fr': 'Virtuose I'},
  description: {'fr': 'Tu as joué 10 fois à plus de 90 %.'},
);

final _states = <_State>[
  _summary('bilan', () => pianoRun(PianoRun.passage)),
  _summary('bilan-parfait', () => pianoRun(PianoRun.perfect)),
  _summary('bilan-sans-passage', () => pianoRun(PianoRun.few)),
  _summary('bilan-vitesse', () => pianoRun(PianoRun.slow)),
  _summary('bilan-deux-scores', () => pianoRun(PianoRun.twoScores)),
  _summary('bilan-avis', () => pianoRun(PianoRun.few), rated: true),
  _step('etape-place', StepRun.placeFreed),
  _step('etape-maitrise', StepRun.mastered),
  _step('partiel-bilan', StepRun.oneHand),
  _step('batterie-partiel-bilan', StepRun.noKick),
  _summary('batterie-bilan', () => drumRun(DrumRun.passage)),
  _summary('batterie-bilan-parfait', () => drumRun(DrumRun.perfect)),
  _summary('batterie-bilan-sans-passage', () => drumRun(DrumRun.few)),
  _summary('batterie-bilan-vitesse', () => drumRun(DrumRun.slow)),
  _summary('batterie-bilan-deux-scores', () => drumRun(DrumRun.twoScores)),
  _review('revoir-manquee', () => pianoRun(PianoRun.passage)),
  _review('revoir-fausse', () => pianoRunWith(wrongPitch: 76)),
  _review('revoir-retard', () => pianoRun(PianoRun.passage)),
  _review('revoir-court', () => pianoRunWith(short: true)),
  _review('revoir-attente', () => pianoRun(PianoRun.waiting)),
  _review('batterie-revoir-manque', () => drumRun(DrumRun.passage)),
  _review('batterie-revoir-retard', () => drumRun(DrumRun.passage)),
  _summary(
    'badge-obtenu',
    () => pianoRun(PianoRun.passage),
    window: (context) => showAnnouncement(
      context,
      BadgeAnnouncement(
        _badge,
        next: _badge.copyWith(threshold: 100, earned: false),
      ),
    ),
  ),
  _summary(
    'niveau-obtenu',
    () => pianoRun(PianoRun.passage),
    window: (context) =>
        showAnnouncement(context, const LevelAnnouncement(4, points: 700)),
  ),
];

/// The step of the review each drawing shows, in the words of its title.
const _steps = {
  'revoir-manquee': 'Ré manqué',
  'revoir-fausse': 'Mi à la place de ré',
  'revoir-retard': 'Fa dièse en retard',
  'revoir-court': 'Fa dièse trop court',
  'revoir-attente': 'Ré trouvé en 0,8 s',
  'batterie-revoir-manque': 'Grosse caisse manquée',
  'batterie-revoir-retard': 'Grosse caisse en retard',
};

const _formats = {
  'mobile': (
    Size(956, 440),
    EdgeInsets.fromLTRB(62, 0, 62, 21),
    TargetPlatform.iOS,
  ),
  'tablette': (
    Size(1376, 1032),
    EdgeInsets.fromLTRB(0, 32, 0, 20),
    TargetPlatform.iOS,
  ),
  'ordinateur': (Size(1440, 900), EdgeInsets.zero, TargetPlatform.macOS),
};

/// Kept in the repository: both themes and every format of the two main
/// screens, and one image of each other state.
bool _kept(String name, Brightness brightness, String format) =>
    const {'bilan', 'revoir-manquee', 'batterie-bilan'}.contains(name) ||
    (brightness == Brightness.dark && format == 'mobile') ||
    (brightness == Brightness.light && format == 'ordinateur');

@GenerateNiceMocks([
  MockSpec<LeaderboardService>(),
  MockSpec<AudioService>(),
  MockSpec<ConnectivityService>(),
  MockSpec<CuratorRewardsService>(),
  MockSpec<AchievementsService>(),
])
void main() {
  setUpAll(() => WidgetsApp.debugAllowBannerOverride = false);
  for (final state in _states) {
    for (final brightness in Brightness.values) {
      for (final MapEntry(key: format, value: (size, insets, platform))
          in _formats.entries) {
        if (!_all && !_kept(state.name, brightness, format)) continue;
        final theme = brightness == Brightness.light ? '-clair' : '';
        final name = '${state.name}$theme-$format';
        testWidgets(name, variant: TargetPlatformVariant.only(platform), (
          tester,
        ) async {
          tester.view
            ..physicalSize = size
            ..devicePixelRatio = 1
            ..padding = FakeViewPadding(
              left: insets.left,
              top: insets.top,
              right: insets.right,
              bottom: insets.bottom,
            );
          tester.platformDispatcher.platformBrightnessTestValue = brightness;
          addTearDown(tester.view.reset);
          addTearDown(
            tester.platformDispatcher.clearPlatformBrightnessTestValue,
          );
          final boards = MockLeaderboardService();
          final drums = state.name.startsWith('batterie');
          when(
            boards.getLeaderboard(
              scoreId: anyNamed('scoreId'),
              mode: anyNamed('mode'),
            ),
          ).thenAnswer(
            (_) async => Leaderboard(
              entries: const [],
              total: drums ? 37 : 48,
              own: LeaderboardEntry(
                rank: drums ? 21 : 12,
                userId: 'me',
                handle: null,
                displayName: null,
                subscore: 91,
                tiebreakMetric: 0,
                achievedAtMs: 0,
              ),
            ),
          );
          final container = ProviderContainer(
            overrides: [
              preferencesServiceProvider.overrideWithValue(
                FakePreferencesService(),
              ),
              tokenStoreProvider.overrideWithValue(FakeTokenStore()),
              connectivityServiceProvider.overrideWithValue(
                MockConnectivityService(),
              ),
              leaderboardServiceProvider.overrideWithValue(boards),
              audioServiceProvider.overrideWithValue(MockAudioService()),
              curatorRewardsServiceProvider.overrideWithValue(
                MockCuratorRewardsService(),
              ),
              achievementsServiceProvider.overrideWithValue(
                MockAchievementsService(),
              ),
              postPlayRatingEligibleProvider.overrideWithValue(true),
              postPlayRatingProvider.overrideWith(
                () => _Rating(
                  state.rated && format != 'mobile'
                      ? const PostPlayRatingData(
                          catalogId: 'c1',
                          rated: RatedState.rated,
                          submittedStars: 4,
                          pointsAwarded: 6,
                        )
                      : const PostPlayRatingData(
                          catalogId: 'c1',
                          rated: RatedState.notRated,
                        ),
                ),
              ),
            ],
          );
          addTearDown(container.dispose);
          container.read(playRewardCueProvider.notifier)
            ..arm('s')
            ..report('s', drums ? 12 : 5);
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: localizedApp(
                RedesignTheme(child: state.page()),
                locale: const Locale('fr'),
              ),
            ),
          );
          await tester.pumpAndSettle();
          if (_steps[state.name] case final title?) {
            for (var i = 0; i < 80; i++) {
              if (find.text(title).evaluate().isNotEmpty) break;
              await tester.tap(find.byTooltip('Erreur suivante'));
              await tester.pump();
            }
            expect(find.text(title), findsOneWidget);
          }
          final context = tester.element(
            state.name.contains('revoir')
                ? find.byType(MistakeReviewPage)
                : find.byType(SessionSummaryPage),
          );
          if (state.window case final window?) {
            unawaited(window(context));
          } else if (state.rated && format == 'mobile') {
            unawaited(showPostPlayRating(context));
            await tester.pumpAndSettle();
            await tester.tap(find.byKey(const Key('star-4')));
          }
          await tester.pumpAndSettle();
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('goldens/run/$name.png'),
          );
          // The timer of the announcements.
          await tester.pump(kAnnouncementDelay);
        });
      }
    }
  }
}
