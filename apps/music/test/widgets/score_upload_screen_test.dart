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
import 'dart:typed_data';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:music/components/form_choices.dart';
import 'package:music/screens/batch_import_screen.dart';
import 'package:music/screens/score_upload_screen.dart';
import 'package:music/services/auth_service.dart';
import 'package:music/services/score_upload_service.dart';
import 'package:music/src/rust/api/musicxml.dart';
import 'package:music/state/catalog_search_notifier.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/state/score_font.dart';
import 'package:music/state/score_upload_notifier.dart';

import '../support/import_harness.dart';
import '../support/notation_fakes.dart';

void main() {
  Future<ImportHarness> openAndPick(
    WidgetTester tester, {
    ImportHarness? harness,
    ImportFormat format = ImportFormat.desktop,
    Locale? locale,
  }) async {
    format.apply(tester);
    final h = harness ?? ImportHarness();
    await h.open(tester, locale: locale);
    await tester.tap(find.byType(FilledButton));
    await ImportHarness.settle(tester);
    // The preview keeps a ticker, which must be gone when the test ends.
    addTearDown(() => tester.pumpWidget(const SizedBox()));
    return h;
  }

  Future<void> tapText(WidgetTester tester, Pattern text) async {
    await tester.tap(find.textContaining(text));
    await tester.pump();
  }

  Future<void> declare(
    WidgetTester tester, {
    String basis = 'I am the author',
  }) async {
    await tapText(tester, 'Beginner');
    await tapText(tester, basis);
    await tapText(tester, 'I certify');
  }

  bool canAdd(WidgetTester tester) => tester
      .widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Add to my scores'),
      )
      .enabled;

  Future<void> add(WidgetTester tester) async {
    await tester.tap(find.text('Add to my scores'));
    await ImportHarness.settle(tester);
  }

  testWidgets('picking a file opens one page where nothing is chosen', (
    tester,
  ) async {
    await openAndPick(tester);

    expect(find.text('Valse du dimanche'), findsOneWidget);
    expect(find.text('Camille Martin'), findsOneWidget);
    final level = tester.widget<SegmentedChoice<PracticeLevel>>(
      find.byType(SegmentedChoice<PracticeLevel>),
    );
    expect(level.selected, isNull);
    final origins = tester.widgetList<ChoiceTile>(find.byType(ChoiceTile));
    expect(origins, hasLength(3));
    expect(origins.where((tile) => tile.selected), isEmpty);
    expect(
      tester.widget<AgreementCheck>(find.byType(AgreementCheck)).checked,
      isFalse,
    );
    expect(canAdd(tester), isFalse);
  });

  testWidgets('adding needs the level, the origin and the certification', (
    tester,
  ) async {
    final h = await openAndPick(tester);
    await tapText(tester, 'Intermediate');
    expect(canAdd(tester), isFalse);
    await tapText(tester, 'Public domain');
    expect(canAdd(tester), isFalse);
    await tapText(tester, 'I certify');
    expect(canAdd(tester), isTrue);
    await tapText(tester, 'I certify');
    expect(canAdd(tester), isFalse);
    await tapText(tester, 'I certify');
    await add(tester);

    verify(
      h.upload.upload(
        data: anyNamed('data'),
        filename: 'valse-du-dimanche.mxl',
        level: PracticeLevel.intermediate,
        rightsBasis: RightsBasis.publicDomain,
        rightsAck: true,
      ),
    ).called(1);
    expect(find.text('1 score added'), findsOneWidget);
    expect(find.text('Added'), findsOneWidget);
  });

  testWidgets('the choices are announced as such to a screen reader', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await openAndPick(tester);
    await declare(tester);
    expect(
      tester.getSemantics(find.text('I am the author')),
      isSemantics(isChecked: true, isInMutuallyExclusiveGroup: true),
    );
    expect(
      tester.getSemantics(find.textContaining('I certify')),
      isSemantics(hasCheckedState: true, isChecked: true),
    );
    semantics.dispose();
  });

  group('the key signature is told, never a key', () {
    for (final (fifths, text) in [
      (0, 'No sharps or flats'),
      (1, '1 sharp'),
      (4, '4 sharps'),
      (-1, '1 flat'),
      (-3, '3 flats'),
    ]) {
      testWidgets(text, (tester) async {
        await openAndPick(
          tester,
          harness: ImportHarness(
            engine: ImportHarness.waltz(
              ImportHarness.summary(keyFifths: fifths),
            ),
          ),
        );
        expect(find.text(text), findsOneWidget);
        expect(find.textContaining(RegExp('major|minor')), findsNothing);
      });
    }

    testWidgets('on a phone too', (tester) async {
      await openAndPick(tester, format: ImportFormat.phone);
      expect(find.text('Key signature'), findsOneWidget);
      expect(find.text('None'), findsOneWidget);
      // Written in the ink of the paper, whatever the theme of the page.
      Color? ink(String text) => tester
          .renderObject<RenderParagraph>(find.text(text))
          .text
          .style
          ?.color;
      expect(ink('None'), ink('Valse du dimanche'));
    });
  });

  testWidgets('a file without a title or composer asks for them', (
    tester,
  ) async {
    final h = await openAndPick(
      tester,
      harness: ImportHarness(
        engine: ImportHarness.waltz(
          ImportHarness.summary(title: null, composer: ' '),
        ),
      ),
    );
    const required = 'A title is required.';
    expect(find.text(required), findsNothing);
    await declare(tester);
    expect(canAdd(tester), isFalse);
    expect(find.text(required), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Ma valse');
    await tester.pump();
    expect(find.text(required), findsNothing);
    await tester.enterText(find.byType(TextField).first, ' ');
    await tester.pump();
    expect(find.text(required), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Ma valse');
    await tester.enterText(find.byType(TextField).last, 'Moi');
    await tester.pump();
    expect(canAdd(tester), isTrue);
    await add(tester);
    verify(
      h.upload.upload(
        data: anyNamed('data'),
        filename: anyNamed('filename'),
        level: anyNamed('level'),
        rightsBasis: anyNamed('rightsBasis'),
        rightsAck: true,
        fallbackTitle: 'Ma valse',
        fallbackComposer: 'Moi',
      ),
    ).called(1);
  });

  group('a refused file says why', () {
    for (final (code, title) in [
      ('no_notes', 'No notes to play in this file'),
      ('too_large', 'This file is too large'),
      ('unparseable', 'This is not a MusicXML file'),
      ('undecodable', 'Unreadable file'),
    ]) {
      testWidgets(code, (tester) async {
        final h = await openAndPick(
          tester,
          harness: ImportHarness(engine: ImportHarness.refusing(code)),
        );
        expect(find.text(title), findsOneWidget);
        expect(
          find.textContaining('valse-du-dimanche.mxl', findRichText: true),
          findsOneWidget,
        );
        expect(find.textContaining(code), findsNothing);
        expect(find.byType(ChoiceTile), findsNothing);

        await tester.tap(find.text('Another file'));
        await ImportHarness.settle(tester);
        verify(h.picker.pickScores()).called(2);
      });
    }

    testWidgets('a drum score, while drums are closed to the player', (
      tester,
    ) async {
      await openAndPick(tester, harness: ImportHarness(engine: _drums()));
      expect(find.text('Drums are not available yet'), findsOneWidget);
      expect(find.textContaining('drums_not_available'), findsNothing);
    });
  });

  testWidgets('a drum score never sounds like a piano', (tester) async {
    final h = await openAndPick(
      tester,
      harness: ImportHarness(engine: _drums(), drumsEnabled: true),
    );
    expect(find.text('Drums'), findsOneWidget);
    // Parse, rebuild with the family, awaited swap, ready.
    await ImportHarness.settle(tester, 30);
    expect(h.container.read(scoreFontProvider), isNot(KitFontStatus.inactive));

    await tester.tap(find.byTooltip('Listen to the score'));
    await ImportHarness.settle(tester);
    expect(h.audio.noteOns, isEmpty);
    expect(h.audio.noteOffs, isEmpty);
  });

  testWidgets('the preview plays to its end, stops, and plays again', (
    tester,
  ) async {
    final h = await openAndPick(tester);
    await tester.tap(find.byTooltip('Listen to the score'));
    await ImportHarness.settle(tester, 4);
    expect(h.audio.noteOns.map((note) => note.pitch), [67]);
    await tester.tap(find.byTooltip('Pause'));
    await ImportHarness.settle(tester, 4);
    expect(h.audio.noteOns.map((note) => note.pitch), [67]);

    await tester.tap(find.byTooltip('Listen to the score'));
    await ImportHarness.settle(tester, 200);
    expect(h.audio.noteOns, hasLength(7));
    await tester.tap(find.byTooltip('Listen to the score'));
    await ImportHarness.settle(tester, 4);
    expect(h.audio.noteOns, hasLength(8));
  });

  testWidgets('a preview that cannot be drawn does not prevent adding', (
    tester,
  ) async {
    await openAndPick(tester, harness: ImportHarness(engine: _Undrawable()));
    expect(find.text('Preview unavailable'), findsOneWidget);
    await declare(tester);
    expect(canAdd(tester), isTrue);
  });

  group('a failure is said above the button, and can be tried again', () {
    for (final (error, message) in <(Object, String)>[
      (const AuthException(AuthError.alreadyExists), 'You already have this'),
      (
        const AuthException(AuthError.rateLimited),
        'You have reached the limit',
      ),
      (const AuthException(AuthError.invalidArgument), 'was not accepted'),
      (const AuthException(AuthError.unauthenticated), 'session has expired'),
      (const AuthException(AuthError.unavailable), 'cannot be reached'),
      (
        const AuthException(
          AuthError.permissionDenied,
          'drums_not_available: closed',
        ),
        'cannot add drum scores',
      ),
      (StateError('boom'), 'was not added'),
    ]) {
      testWidgets(message, (tester) async {
        final h = await openAndPick(tester);
        h.accept(failures: {'valse-du-dimanche.mxl': error});
        await declare(tester);
        await add(tester);
        expect(find.textContaining(message), findsOneWidget);
        expect(find.textContaining('Exception'), findsNothing);
        expect(find.textContaining('boom'), findsNothing);

        h.accept();
        await add(tester);
        expect(find.text('1 score added'), findsOneWidget);
      });
    }
  });

  testWidgets('while it is sent, nothing can be changed or sent twice', (
    tester,
  ) async {
    final h = await openAndPick(tester);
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
    await add(tester);
    expect(find.text('Adding your score'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
    expect(
      tester
          .widgetList<ChoiceTile>(find.byType(ChoiceTile))
          .where((tile) => tile.onPressed != null),
      isEmpty,
    );
    gate.completeError(StateError('late'));
    await ImportHarness.settle(tester);
    expect(canAdd(tester), isTrue);
  });

  group('the result', () {
    testWidgets('proposes the score only when the player asks', (tester) async {
      final h = await openAndPick(tester);
      await declare(tester);
      await add(tester);
      verifyNever(_anyProposal(h));

      await tester.tap(find.text('Propose to catalog'));
      await ImportHarness.settle(tester);
      await tester.tap(find.byKey(const Key('propose-attest')));
      await ImportHarness.settle(tester);
      await tester.tap(find.byKey(const Key('propose-submit')));
      await ImportHarness.settle(tester, 20);
      verify(_anyProposal(h)).called(1);
      expect(find.byType(ScoreUploadScreen), findsNothing);
    });

    testWidgets('stays on the page when the proposal is dismissed', (
      tester,
    ) async {
      final h = await openAndPick(tester);
      await declare(tester);
      await add(tester);
      await tester.tap(find.text('Propose to catalog'));
      await ImportHarness.settle(tester);
      Navigator.of(
        tester.element(find.byKey(const Key('propose-attest'))),
      ).pop();
      await ImportHarness.settle(tester);
      verifyNever(_anyProposal(h));
      expect(find.text('1 score added'), findsOneWidget);
    });

    testWidgets('never proposes one kept for personal use', (tester) async {
      await openAndPick(tester);
      await declare(tester, basis: 'For my personal use');
      await add(tester);
      expect(find.text('1 score added'), findsOneWidget);
      expect(find.text('Propose to catalog'), findsNothing);
    });

    testWidgets('leads to the scores of the player', (tester) async {
      final h = await openAndPick(tester);
      final search = h.container.listen(catalogSearchProvider, (_, _) {});
      await declare(tester);
      await add(tester);
      await tester.tap(find.text('See my scores'));
      await ImportHarness.settle(tester, 20);
      expect(find.byType(ScoreUploadScreen), findsNothing);
      expect(search.read().myScoresOnly, isTrue);
    });
  });

  testWidgets('the cross leaves the import', (tester) async {
    await openAndPick(tester);
    await tester.tap(find.byTooltip('Close'));
    await ImportHarness.settle(tester, 20);
    expect(find.byType(ScoreUploadScreen), findsNothing);
  });

  testWidgets('the system back returns to the file, then leaves', (
    tester,
  ) async {
    await openAndPick(tester);
    await declare(tester);
    await tester.binding.handlePopRoute();
    await ImportHarness.settle(tester, 20);
    expect(find.byType(ScoreUploadScreen), findsOneWidget);
    expect(find.byType(ChoiceTile), findsNothing);

    // Another file starts with nothing declared.
    await tester.tap(find.byType(FilledButton));
    await ImportHarness.settle(tester);
    expect(
      tester
          .widgetList<ChoiceTile>(find.byType(ChoiceTile))
          .where((tile) => tile.selected),
      isEmpty,
    );
    expect(canAdd(tester), isFalse);

    await tester.binding.handlePopRoute();
    await ImportHarness.settle(tester, 20);
    await tester.binding.handlePopRoute();
    await ImportHarness.settle(tester, 20);
    expect(find.byType(ScoreUploadScreen), findsNothing);
  });

  group('on a computer', () {
    DropDoneDetails dropped(List<String> names) => DropDoneDetails(
      files: [
        for (final name in names)
          DropItemFile.fromData(
            Uint8List.fromList([1]),
            name: name,
            path: name,
          ),
      ],
      localPosition: Offset.zero,
      globalPosition: Offset.zero,
    );

    testWidgets(
      'a file can be dropped, several open the batch',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
        ImportFormat.desktop.apply(tester);
        final h = ImportHarness(engine: ImportHarness.refusing('no_notes'));
        await h.open(tester);
        expect(find.text('Drop your score here'), findsOneWidget);
        DropTarget target() => tester.widget(find.byType(DropTarget));
        target().onDragDone!(dropped(['one.mxl']));
        await ImportHarness.settle(tester);
        expect(find.text('No notes to play in this file'), findsOneWidget);

        target().onDragDone!(dropped(['one.mxl', 'two.mxl']));
        await ImportHarness.settle(tester, 20);
        expect(find.byType(BatchImportScreen), findsOneWidget);
        expect(find.text('Add 2 scores'), findsOneWidget);
      },
    );

    testWidgets(
      'and nowhere else',
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      (tester) async {
        ImportFormat.tablet.apply(tester);
        await ImportHarness().open(tester);
        expect(find.text('Choose your score'), findsOneWidget);
        expect(find.byType(DropTarget), findsNothing);
      },
    );
  });

  // A text too wide or too high throws while it is laid out.
  group('small phone, large text', () {
    for (final locale in ['en', 'fr', 'es', 'it']) {
      testWidgets(locale, (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        for (final harness in [
          ImportHarness(engine: ImportHarness.refusing('no_notes')),
          ImportHarness(
            engine: ImportHarness.waltz(
              ImportHarness.summary(title: null, composer: null),
            ),
          ),
        ]) {
          ImportFormat.phone.apply(tester);
          tester.view
            ..physicalSize = const Size(667, 375)
            ..padding = FakeViewPadding.zero;
          await harness.open(tester, locale: Locale(locale));
          await tester.tap(find.byType(FilledButton));
          await ImportHarness.settle(tester);
          expect(tester.takeException(), isNull);
          harness.container.read(scoreUploadNotifierProvider.notifier)
            ..setFallbackTitle('')
            ..setFallbackComposer('');
          await ImportHarness.settle(tester);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        }
      });
    }
  });
}

FakeNotationEngine _drums() => FakeNotationEngine(
  validateOutcome: ValidationOutcome(
    summary: ImportHarness.summary(instrument: InstrumentKind.percussion),
  ),
  document: sampleDrumDocument(),
);

Future<void> _anyProposal(ImportHarness h) => h.upload.propose(
  scoreId: anyNamed('scoreId'),
  license: anyNamed('license'),
  attestation: anyNamed('attestation'),
  attribution: anyNamed('attribution'),
  resubmissionNote: anyNamed('resubmissionNote'),
);

/// Accepts the file, then fails to engrave it.
class _Undrawable extends FakeNotationEngine {
  @override
  Future<ValidationOutcome> validate(_) async =>
      ValidationOutcome(summary: ImportHarness.summary());

  @override
  Future<ScoreDocument> parse(_) => Future.error(StateError('no engraving'));
}
