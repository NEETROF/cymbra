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
import 'package:music/services/leaderboard_service.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/services/rating_service.dart';
import 'package:music/state/leaderboard.dart';
import 'package:music/state/performance_scoring_core.dart';
import 'package:music/state/post_play_rating_notifier.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/state/session_summary.dart';
import 'package:music/state/session_notifier.dart';
import 'package:music/widgets/app_snackbar.dart';
import 'package:music/widgets/post_play_rating.dart';
import 'package:music/widgets/session_summary_modal.dart';

import '../support/localized.dart';
import '../support/prefs_fakes.dart';
import '../support/rating_fakes.dart';
import '../support/run_fixtures.dart';

/// The summary's standing block needs a leaderboard seam; an empty board keeps
/// these tests on the rating affordance.
class _EmptyLeaderboardService implements LeaderboardService {
  @override
  Future<Leaderboard> getLeaderboard({
    required String scoreId,
    required LeaderboardMode mode,
    int offset = 0,
    int limit = 50,
  }) async => Leaderboard.empty;

  @override
  Future<Map<String, LeaderboardStanding>> getMyStandings(
    List<String> scoreIds,
  ) async => const {};
}

const _catalogEntry = CatalogEntry(
  id: 'catalog:c1',
  title: 'Piece',
  composer: 'Composer',
  assetPath: '',
  level: PracticeLevel.beginner,
  catalogId: 'c1',
);

const _bundledEntry = CatalogEntry(
  id: 'ode-to-joy',
  title: 'Ode to Joy',
  composer: 'Beethoven',
  assetPath: 'assets/scores/beginner/ode_to_joy.musicxml',
  level: PracticeLevel.beginner,
);

/// Runs out the toast's auto-dismiss timer. A test that ends while a toast is up
/// leaves a pending timer, which the test binding reports as a failure.
Future<void> _letToastExpire(WidgetTester tester) async {
  await tester.pump(kToastDuration);
  await tester.pumpAndSettle();
}

final _summaryClose = find.byTooltip('Close the summary');
final _window = find.byKey(const Key('post-play-rating-window'));

/// The localized strings the toasts carry (the test app runs in English).
const _thanksText = 'Thanks for your rating';
const _failureText = 'Your rating could not be saved. Tap a star to try again.';

late FakeRatingService rating;
late FakePreferencesService prefs;

/// A root container with every seam the prompt touches. Root (not a nested
/// ProviderScope) so the keepAlive overrides stay off `custom_lint`'s
/// scoped-providers rule — the repo convention.
ProviderContainer _container({
  CatalogEntry? selected = _catalogEntry,
  bool online = true,
  bool failSubmit = false,
  Map<String, String>? storedPrefs,
}) {
  rating = FakeRatingService(fail: failSubmit);
  prefs = FakePreferencesService(storedPrefs);
  final c = ProviderContainer(
    overrides: [
      ratingServiceProvider.overrideWithValue(rating),
      preferencesServiceProvider.overrideWithValue(prefs),
      canUseOnlineServicesProvider.overrideWithValue(online),
      leaderboardServiceProvider.overrideWithValue(_EmptyLeaderboardService()),
    ],
  );
  if (selected != null) {
    c.read(selectedScoreProvider.notifier).select(selected);
  }
  return c;
}

SessionResult _result() => SessionResult.fromJudgments(
  pieceId: 'c1',
  title: 'Piece',
  hands: 'both',
  judgments: [
    const NoteJudgment(
      noteIndex: 0,
      pitch: 60,
      startMs: 0,
      waitMode: false,
      verdict: TimingVerdict.perfect,
      timingOffsetMs: 0,
      sustainRatio: 1,
    ),
  ],
  bestCombo: 1,
  playedAtMs: 0,
  speed: 1,
);

/// Opens the summary modal inside [c] and returns the chosen action holder.
Future<List<SummaryAction>> _openSummary(
  WidgetTester tester,
  ProviderContainer c, {
  Size size = const Size(1440, 900),
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final actions = <SummaryAction>[];
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: c,
      child: localizedApp(
        PostPlayRatingToastListener(
          child: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async => actions.add(
                  (await showSessionSummary(
                    context,
                    _result(),
                    score: pianoRun(PianoRun.few).score,
                  )).action,
                ),
                child: const Text('go'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  // Let the notifier's async build (prefs + rated read) resolve before opening.
  await tester.pumpAndSettle();
  await tester.tap(find.text('go'));
  await tester.pumpAndSettle();
  return actions;
}

void main() {
  // The toast lives in the root overlay with its own auto-dismiss timer; a test
  // that ends while it is still up would leave a pending timer behind.
  tearDown(dismissAppToast);

  group('summary modal', () {
    testWidgets('offers the rating for an eligible score', (tester) async {
      final c = _container();
      addTearDown(c.dispose);
      await _openSummary(tester, c);
      expect(find.byKey(const Key('star-5')), findsOneWidget);
    });

    testWidgets('shows nothing for a bundled score', (tester) async {
      final c = _container(selected: _bundledEntry);
      addTearDown(c.dispose);
      await _openSummary(tester, c);
      expect(find.byKey(const Key('star-5')), findsNothing);
      // The modal is otherwise exactly its old self.
      expect(find.byKey(const Key('summary-retry')), findsOneWidget);
    });

    testWidgets('shows nothing for a signed-out player', (tester) async {
      final c = _container(online: false);
      addTearDown(c.dispose);
      await _openSummary(tester, c);
      expect(find.byKey(const Key('star-5')), findsNothing);
    });

    testWidgets('shows nothing for an already-rated score', (tester) async {
      final c = _container();
      addTearDown(c.dispose);
      // Rate it first, so the server-truth read reports it as rated.
      await rating.submit(
        catalogId: 'c1',
        verdict: RatingVerdict.like,
        stars: 4,
      );
      await _openSummary(tester, c);
      expect(find.byKey(const Key('star-5')), findsNothing);
    });

    testWidgets('rating submits and does NOT dismiss the modal', (
      tester,
    ) async {
      final c = _container();
      addTearDown(c.dispose);
      final actions = await _openSummary(tester, c);
      await tester.tap(find.byKey(const Key('star-4')));
      await tester.pumpAndSettle();
      // Submitted with the deck's derived verdict…
      expect(rating.submissions, [
        (catalogId: 'c1', verdict: RatingVerdict.like, stars: 4),
      ]);
      // …the modal is still up, still awaiting an explicit choice…
      expect(actions, isEmpty);
      expect(find.byKey(const Key('summary-retry')), findsOneWidget);
      // …and the row says thank you where it was, without a toast.
      expect(
        find.descendant(
          of: find.byType(PostPlayRatingRow),
          matching: find.text(_thanksText),
        ),
        findsOneWidget,
      );
      expect(find.byType(AppToast), findsNothing);
      // Given once and for all.
      await tester.tap(find.byKey(const Key('star-1')));
      await tester.pumpAndSettle();
      expect(rating.submissions, hasLength(1));
      // Quitting still works afterwards.
      await tester.tap(_summaryClose);
      await tester.pumpAndSettle();
      expect(actions, [SummaryAction.close]);
    });

    testWidgets('quitting without answering leaves the offer standing', (
      tester,
    ) async {
      // The point of the design change: closing the summary to leave is not a
      // statement about the piece, so nothing is recorded and the next run asks
      // again.
      final c = _container();
      addTearDown(c.dispose);
      final actions = await _openSummary(tester, c);
      await tester.tap(_summaryClose);
      await tester.pumpAndSettle();
      expect(actions, [SummaryAction.close]);
      expect(rating.submissions, isEmpty);
      expect(prefs.store[PostPlayRating.prefsKey], isNull);
      // Re-opening the summary offers it again.
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('star-5')), findsOneWidget);
    });

    testWidgets('a failed submission is reported by a localized toast', (
      tester,
    ) async {
      final c = _container(failSubmit: true);
      addTearDown(c.dispose);
      final actions = await _openSummary(tester, c);
      await tester.tap(find.byKey(const Key('star-2')));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppToast, _failureText), findsOneWidget);
      expect(find.textContaining('Exception'), findsNothing);
      // No thanks was promised for a rating that did not land.
      expect(find.widgetWithText(AppToast, _thanksText), findsNothing);
      await _letToastExpire(tester);
      // The actions still work.
      await tester.tap(_summaryClose);
      await tester.pumpAndSettle();
      expect(actions, [SummaryAction.close]);
    });

    testWidgets('a failed rating can be given again', (tester) async {
      final c = _container(failSubmit: true);
      addTearDown(c.dispose);
      await _openSummary(tester, c);
      await tester.tap(find.byKey(const Key('star-2')));
      await tester.pumpAndSettle();
      expect(find.text('Do you like this score?'), findsOneWidget);
      expect(
        tester.widget<IconButton>(find.byKey(const Key('star-2'))).onPressed,
        isNotNull,
      );
      await _letToastExpire(tester);
    });
  });

  // Its end-of-piece screen has no room for the stars.
  group('on a phone, the question comes on the way out', () {
    for (final size in const [Size(956, 440), Size(568, 320)]) {
      testWidgets('answered with stars, at $size', (tester) async {
        final c = _container();
        addTearDown(c.dispose);
        final actions = await _openSummary(tester, c, size: size);
        expect(find.byKey(const Key('star-5')), findsNothing);
        await tester.tap(_summaryClose);
        await tester.pumpAndSettle();
        expect(_window, findsOneWidget);
        // Nothing to send yet.
        final send = find.widgetWithText(FilledButton, 'Send');
        expect(tester.widget<FilledButton>(send).onPressed, isNull);
        await tester.tap(find.byKey(const Key('star-4')));
        await tester.pumpAndSettle();
        expect(rating.submissions, isEmpty);
        await tester.tap(send);
        await tester.pumpAndSettle();
        expect(rating.submissions.single.stars, 4);
        expect(actions, [SummaryAction.close]);
        expect(find.widgetWithText(AppToast, _thanksText), findsOneWidget);
        await _letToastExpire(tester);
      });
    }

    testWidgets('refused, it is never asked again', (tester) async {
      final c = _container();
      addTearDown(c.dispose);
      final actions = await _openSummary(tester, c, size: const Size(956, 440));
      await tester.tap(_summaryClose);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('post-play-rating-skip')));
      await tester.pumpAndSettle();
      expect(actions, [SummaryAction.close]);
      expect(prefs.store[PostPlayRating.prefsKey], 'c1');
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      await tester.tap(_summaryClose);
      await tester.pumpAndSettle();
      expect(_window, findsNothing);
      expect(actions, [SummaryAction.close, SummaryAction.close]);
    });

    testWidgets('closed with its cross, it says nothing about the piece', (
      tester,
    ) async {
      final c = _container();
      addTearDown(c.dispose);
      final actions = await _openSummary(tester, c, size: const Size(956, 440));
      await tester.tap(_summaryClose);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(actions, [SummaryAction.close]);
      expect(rating.submissions, isEmpty);
      expect(prefs.store[PostPlayRating.prefsKey], isNull);
    });
  });
}
