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

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:music/components/form_choices.dart';
import 'package:music/components/score_file_row.dart';
import 'package:music/screens/batch_import_screen.dart';
import 'package:music/screens/score_upload_screen.dart';
import 'package:music/services/auth_service.dart';
import 'package:music/services/score_upload_service.dart';
import 'package:music/state/catalog_search_notifier.dart';
import 'package:music/state/score_catalog.dart';

import '../support/import_harness.dart';

void main() {
  Future<ImportHarness> openBatch(
    WidgetTester tester, {
    List<String> names = const ['a.mxl', 'b.mxl', 'c.mxl', 'd.mxl', 'e.mxl'],
    int? remaining,
    Locale? locale,
    ImportFormat format = ImportFormat.desktop,
  }) async {
    format.apply(tester);
    final h = ImportHarness(
      picks: [for (final name in names) ImportHarness.file(name)],
      // No title: the rows are named after the files.
      engine: ImportHarness.waltz(ImportHarness.summary(title: null)),
    );
    if (remaining != null) {
      when(h.upload.uploadAllowance()).thenAnswer(
        (_) async =>
            UploadAllowance(remaining: remaining, max: 9, windowDays: 7),
      );
    }
    await h.open(tester, locale: locale);
    await tester.tap(find.byType(FilledButton));
    await ImportHarness.settle(tester, 20);
    expect(find.byType(BatchImportScreen), findsOneWidget);
    return h;
  }

  bool canAdd(WidgetTester tester) =>
      tester.widget<FilledButton>(find.byType(FilledButton)).enabled;

  Future<void> declare(WidgetTester tester) async {
    for (final text in ['Beginner', 'For my personal use', 'I certify']) {
      expect(canAdd(tester), isFalse);
      await tester.tap(find.textContaining(text));
      await tester.pump();
    }
    expect(canAdd(tester), isTrue);
  }

  testWidgets('the files are listed and nothing is chosen', (tester) async {
    await openBatch(tester);
    expect(find.text('Add 5 scores'), findsOneWidget);
    expect(find.byType(ScoreFileRow), findsNWidgets(5));
    expect(
      tester
          .widget<SegmentedChoice<PracticeLevel>>(
            find.byType(SegmentedChoice<PracticeLevel>),
          )
          .selected,
      isNull,
    );
    expect(
      tester
          .widgetList<ChoiceTile>(find.byType(ChoiceTile))
          .where((tile) => tile.selected),
      isEmpty,
    );
    expect(
      tester.widget<AgreementCheck>(find.byType(AgreementCheck)).checked,
      isFalse,
    );
    await declare(tester);
  });

  testWidgets('each file says what became of it', (tester) async {
    final h = await openBatch(tester);
    h.accept(
      failures: {
        'b.mxl': const AuthException(AuthError.alreadyExists),
        'c.mxl': const AuthException(AuthError.invalidArgument),
        'd.mxl': const AuthException(AuthError.rateLimited),
        'e.mxl': StateError('boom'),
      },
    );
    await declare(tester);
    await tester.tap(find.text('Add the 5 scores'));
    await ImportHarness.settle(tester);

    expect(find.text('1 score added'), findsOneWidget);
    for (final outcome in [
      'Added',
      'You already have it',
      'Unreadable file',
      'Limit reached',
      'Not added',
    ]) {
      expect(find.text(outcome), findsOneWidget);
    }
    expect(find.textContaining('boom'), findsNothing);

    final search = h.container.listen(catalogSearchProvider, (_, _) {});
    await tester.tap(find.text('See my scores'));
    await ImportHarness.settle(tester, 30);
    expect(search.read().myScoresOnly, isTrue);
    expect(find.byType(ScoreUploadScreen), findsNothing);
  });

  testWidgets('the progress takes the place of the button', (tester) async {
    final h = await openBatch(tester, names: ['a.mxl', 'b.mxl']);
    final gate = Completer<ContributedScore>();
    when(
      h.upload.upload(
        data: anyNamed('data'),
        filename: anyNamed('filename'),
        level: anyNamed('level'),
        rightsBasis: anyNamed('rightsBasis'),
        rightsAck: anyNamed('rightsAck'),
      ),
    ).thenAnswer((_) => gate.future);
    await declare(tester);
    await tester.tap(find.text('Add the 2 scores'));
    await tester.pump();
    expect(find.text('Adding 1 of 2'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
    expect(find.byTooltip('Remove a'), findsNothing);
    gate.completeError(StateError('late'));
    await ImportHarness.settle(tester);
    expect(find.text('No score added'), findsOneWidget);
  });

  testWidgets('too many files are announced before anything is sent', (
    tester,
  ) async {
    final h = await openBatch(tester, remaining: 2);
    expect(find.textContaining('You can add 2 more scores'), findsOneWidget);
    expect(find.textContaining('Premium'), findsNothing);
    verifyNever(
      h.upload.upload(
        data: anyNamed('data'),
        filename: anyNamed('filename'),
        level: anyNamed('level'),
        rightsBasis: anyNamed('rightsBasis'),
        rightsAck: anyNamed('rightsAck'),
      ),
    );
    // Not an obstacle: the player may go on.
    await declare(tester);
  });

  testWidgets('a file can be taken out; taking the last returns to picking', (
    tester,
  ) async {
    await openBatch(tester, names: ['a.mxl', 'b.mxl']);
    await tester.tap(find.byTooltip('Remove a'));
    await ImportHarness.settle(tester);
    expect(find.text('Add 1 score'), findsOneWidget);
    expect(find.byType(ScoreFileRow), findsOneWidget);
    await tester.tap(find.byTooltip('Remove b'));
    await ImportHarness.settle(tester, 20);
    expect(find.byType(BatchImportScreen), findsNothing);
    expect(find.text('Choose your score'), findsOneWidget);
  });

  testWidgets('the cross leaves the whole import', (tester) async {
    await openBatch(tester);
    await tester.tap(find.byTooltip('Close'));
    await ImportHarness.settle(tester, 30);
    expect(find.byType(ScoreUploadScreen), findsNothing);
    expect(find.text('open import'), findsOneWidget);
  });

  // A text too wide or too high throws while it is laid out.
  for (final locale in ['en', 'fr', 'es', 'it']) {
    testWidgets('small phone, large text: $locale', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.view.physicalSize = const Size(667, 375);
      final h = await openBatch(
        tester,
        locale: Locale(locale),
        format: ImportFormat.phone,
        remaining: 2,
      );
      tester.view
        ..physicalSize = const Size(667, 375)
        ..padding = FakeViewPadding.zero;
      await ImportHarness.settle(tester);
      expect(tester.takeException(), isNull);
      expect(h.container, isNotNull);
    });
  }
}
