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
import 'package:flutter_test/flutter_test.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/state/performance_scoring_core.dart';
import 'package:music/state/session_summary.dart';
import 'package:music/theme/cymbra_theme.dart';
import 'package:music/widgets/session_summary_modal.dart';

SessionResult _result(double percent) => SessionResult(
  pieceId: 'ode-to-joy',
  title: 'Ode to Joy (theme)',
  hands: 'both',
  overallSyncPct: percent,
  runMode: RunMode.free,
  freeSyncPct: percent,
  waitSyncPct: null,
  freeOnsetCount: 10,
  waitOnsetCount: 0,
  avgFreeOffsetMs: 0,
  avgReactionMs: null,
  timing: percent,
  correctness: percent,
  sustain: percent,
  verdictCounts: const {},
  wrongNotes: 0,
  bestCombo: 0,
  notes: const [],
  playedAtMs: 0,
  speed: 1,
);

void main() {
  Future<Future<SummaryAction>> open(
    WidgetTester tester,
    double percent,
  ) async {
    late Future<SummaryAction> action;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCymbraTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: const [Locale('en')],
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () =>
                action = showSessionSummary(context, _result(percent)),
            child: const Text('end'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('end'));
    await tester.pumpAndSettle();
    return action;
  }

  Color scoreColour(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const Key('summary-score'))).style!.color!;

  testWidgets('a run ends on its score, in the colour of its tier', (
    tester,
  ) async {
    await open(tester, 87.4);
    expect(find.text('87%'), findsOneWidget);
    expect(scoreColour(tester), CymbraColors.primary);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    await open(tester, 12);
    expect(find.text('12%'), findsOneWidget);
    expect(scoreColour(tester), CymbraColors.error);
  });

  testWidgets('Retry is the only thing it offers besides leaving', (
    tester,
  ) async {
    final action = await open(tester, 50);
    expect(find.byType(FilledButton), findsNothing);

    await tester.tap(find.byType(OutlinedButton));
    await tester.pumpAndSettle();

    expect(await action, SummaryAction.retry);
  });

  testWidgets('the cross leaves', (tester) async {
    final action = await open(tester, 50);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    expect(await action, SummaryAction.close);
  });
}
