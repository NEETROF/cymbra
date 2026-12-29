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

/// The windows, messages and pages that no other picture shows, over an empty
/// page, to be compared with the drawings of the same names in
/// `design/music/project/`. Tagged `golden`; refresh with:
///   flutter test --tags golden test/screenshots/window_screens_test.dart \
///     --update-goldens
@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:music/components/opening_staff.dart';
import 'package:music/components/short_message.dart';
import 'package:music/screens/onboarding/sign_in_invitation.dart';
import 'package:music/services/content_report_service.dart';
import 'package:music/services/leaderboard_service.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/services/push_service.dart';
import 'package:music/state/foreground_notification.dart';
import 'package:music/state/leaderboard.dart';
import 'package:music/state/notation_data.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/theme/redesign_theme.dart';
import 'package:music/widgets/foreground_notification_banner.dart';
import 'package:music/widgets/leaderboard_view.dart';
import 'package:music/widgets/report_content_sheet.dart';
import 'package:music/widgets/score_refusal_window.dart';

import '../support/auth_harness.dart';
import '../support/localized.dart';
import '../support/prefs_fakes.dart';
import '../support/screen_shots.dart';
import '../widgets/report_content_sheet_test.mocks.dart';
import 'window_screens_test.mocks.dart';

typedef _Open = void Function(BuildContext context, WidgetRef ref);

void _report(BuildContext context, WidgetRef ref) => showReportContentSheet(
  context,
  target: ReportTarget.catalogScore,
  targetId: 'score-1',
);

Future<void> _note(WidgetTester tester) async {
  await tester.tap(find.text('Il est faux ou injouable'));
  await tester.enterText(
    find.byKey(const Key('report-note')),
    'La main gauche manque à partir de la mesure 9.',
  );
}

final _windows = <String, (_Open, Future<void> Function(WidgetTester)?)>{
  'signaler': (_report, _note),
  'signaler-echec': (
    _report,
    (tester) async {
      await _note(tester);
      await tester.tap(find.byKey(const Key('report-submit')));
    },
  ),
  'message': (
    (context, _) => showShortMessage(context, 'Signalement envoyé, merci'),
    null,
  ),
  'message-action': (
    (context, _) => showShortMessage(
      context,
      'Partition ajoutée à Concert de juin',
      action: 'Annuler',
      onAction: () {},
    ),
    null,
  ),
  'notification': (
    (_, ref) => ref
        .read(foregroundNotificationProvider.notifier)
        .show(
          const PushForegroundMessage(
            title: 'Ta série t’attend',
            body: 'Joue un morceau pour passer à 6 jours.',
            data: {
              kPushForegroundDataKey: 'true',
              'category': 'practice_streak',
              kPushRouteDataKey: '/practice',
            },
          ),
        ),
    null,
  ),
  'connexion-proposee-classements': (
    (context, ref) => inviteSignIn(context, ref, SignInBenefit.leaderboards),
    null,
  ),
  'connexion-premier-score': (
    (context, _) => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const RedesignTheme(
          child: FirstRunInvitationScreen(
            entry: CatalogEntry(
              id: 'ode',
              title: 'Ode à la joie',
              composer: 'Ludwig van Beethoven',
              level: PracticeLevel.beginner,
              openingNotes: _ode,
            ),
            score: 72,
          ),
        ),
      ),
    ),
    null,
  ),
  'classements-morceau': (
    (context, _) => showLeaderboard(
      context,
      scoreId: 'ode',
      title: 'Ode à la joie',
      onPlay: () {},
      opening: const OpeningStaff(
        openingNotes: _ode,
        drums: false,
        timeSignature: '4/4',
      ),
    ),
    null,
  ),
  'morceau-retire': (
    (context, _) => showScoreRefusal(
      context,
      ScoreLoadFailure.notFound,
      onBrowse: ({required mine}) {},
    ),
    null,
  ),
  'trop-ouvertures': (
    (context, _) => showScoreRefusal(
      context,
      ScoreLoadFailure.rateLimited,
      onBrowse: ({required mine}) {},
    ),
    null,
  ),
};

const _ode =
    '1 G2 0 4/4 E4/4 E4/4 F4/4 G4/4 | G4/4 F4/4 E4/4 D4/4 | '
    'C4/4 C4/4 D4/4 E4/4';

LeaderboardEntry _rank(int rank, String? name, double score) =>
    LeaderboardEntry(
      rank: rank,
      userId: 'player-$rank',
      handle: name,
      displayName: null,
      subscore: score,
      tiebreakMetric: 10,
      achievedAtMs: 1,
    );

LeaderboardService _ranking() {
  final service = MockLeaderboardService();
  when(
    service.getLeaderboard(
      scoreId: anyNamed('scoreId'),
      mode: anyNamed('mode'),
      offset: anyNamed('offset'),
      limit: anyNamed('limit'),
    ),
  ).thenAnswer(
    (_) async => Leaderboard(
      total: 61,
      own: _rank(29, 'Camille', 78),
      entries: [
        for (final (i, (name, score)) in const [
          ('Pianissimo', 99.0),
          ('Noam', 98.0),
          ('Mirabelle', 97.0),
          ('Lou', 96.0),
          (null, 95.0),
          ('Hugo', 93.0),
          ('Inès', 92.0),
          ('Tom', 91.0),
        ].indexed)
          _rank(i + 1, name, score),
      ],
    ),
  );
  return service;
}

ContentReportService _failing() {
  final service = MockContentReportService();
  when(
    service.report(
      target: anyNamed('target'),
      targetId: anyNamed('targetId'),
      reason: anyNamed('reason'),
      note: anyNamed('note'),
    ),
  ).thenThrow(Exception('offline'));
  return service;
}

@GenerateNiceMocks([MockSpec<LeaderboardService>()])
void main() {
  WidgetsApp.debugAllowBannerOverride = false;
  for (final MapEntry(key: name, value: (open, go)) in _windows.entries) {
    for (final shot in wholeShots()) {
      final file = 'Refonte-$name-${shot.suffix}';
      testWidgets(file, (tester) async {
        await shot.on(() async {
          setDevice(tester, shot);
          tester.view
            ..physicalSize = shot.size
            ..devicePixelRatio = 1;
          final container = ProviderContainer(
            overrides: [
              ...authOverrides(),
              contentReportServiceProvider.overrideWithValue(_failing()),
              leaderboardServiceProvider.overrideWithValue(_ranking()),
              preferencesServiceProvider.overrideWithValue(
                FakePreferencesService(),
              ),
            ],
          );
          addTearDown(container.dispose);
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: localizedApp(
                Stack(
                  children: [
                    Scaffold(
                      body: Consumer(
                        builder: (context, ref, _) => TextButton(
                          onPressed: () => open(context, ref),
                          child: const SizedBox(width: 20, height: 20),
                        ),
                      ),
                    ),
                    const ForegroundNotificationLayer(),
                  ],
                ),
                locale: const Locale('fr'),
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byType(TextButton));
          await tester.pump(const Duration(milliseconds: 600));
          await tester.pump(const Duration(milliseconds: 600));
          await go?.call(tester);
          await tester.pump(const Duration(milliseconds: 600));
          await expectShot(file);
          await tester.pump(const Duration(seconds: 12));
          await tester.pumpAndSettle();
        });
      });
    }
  }
}
