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
import 'package:music/screens/batch_import_screen.dart';
import 'package:music/screens/score_upload_screen.dart';
import 'package:music/services/auth_service.dart';
import 'package:music/services/notation_engine.dart';
import 'package:music/services/score_upload_service.dart';
import 'package:music/src/rust/api/musicxml.dart';
import 'package:music/state/app_theme_choice.dart';
import 'package:music/state/batch_import_notifier.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/state/score_upload_notifier.dart';

import '../support/import_harness.dart';
import '../support/notation_fakes.dart';

/// The import next to its approved drawings: one image per drawing, named after
/// it (`design/music/project/Refonte-<name>.dc.html`). The choices of the
/// drawings are made first, since the app never makes them.
void main() {
  const files = [
    'valse-du-dimanche.mxl',
    'petit-matin.musicxml',
    'chopin-op28-4.mxl',
    'ritournelle.xml',
    'sans-titre-3.xml',
  ];

  Future<void> declareOne(ImportHarness h) async {
    h.container.read(scoreUploadNotifierProvider.notifier)
      ..setLevel(PracticeLevel.beginner)
      ..setRightsBasis(RightsBasis.privateUse)
      ..setRightsAck(true);
  }

  Future<void> declareAll(ImportHarness h) async {
    h.container.read(batchImportNotifierProvider.notifier)
      ..setLevel(PracticeLevel.beginner)
      ..setRightsBasis(RightsBasis.privateUse)
      ..setRightsAck(true);
  }

  final states =
      <
        String,
        (
          NotationEngine?,
          List<String>,
          Future<void> Function(WidgetTester, ImportHarness),
        )
      >{
        'import': (null, ['valse-du-dimanche.mxl'], (_, _) async {}),
        'import-verifier': (
          null,
          ['valse-du-dimanche.mxl'],
          (tester, h) async {
            await tester.tap(find.byType(FilledButton));
            await ImportHarness.settle(tester);
            await declareOne(h);
          },
        ),
        'import-refus': (
          ImportHarness.refusing('no_notes'),
          ['valse-scan.musicxml'],
          (tester, _) => tester.tap(find.byType(FilledButton)),
        ),
        'import-plusieurs': (
          _NamedScores(),
          files,
          (tester, h) async {
            await tester.tap(find.byType(FilledButton));
            await ImportHarness.settle(tester);
            await declareAll(h);
          },
        ),
        'import-resultat': (
          _NamedScores(),
          files,
          (tester, h) async {
            await tester.tap(find.byType(FilledButton));
            await ImportHarness.settle(tester);
            h.accept(
              failures: const {
                'chopin-op28-4.mxl': AuthException(AuthError.alreadyExists),
                'sans-titre-3.xml': AuthException(AuthError.invalidArgument),
              },
            );
            await declareAll(h);
            await h.container.read(batchImportNotifierProvider.notifier).run();
          },
        ),
      };

  for (final MapEntry(key: name, value: (engine, picks, prepare))
      in states.entries) {
    for (final theme in [AppThemeChoice.dark, AppThemeChoice.light]) {
      for (final format in ImportFormat.values) {
        final drawing =
            '$name${theme == AppThemeChoice.light ? '-clair' : ''}'
            '-${format.drawing}';
        testWidgets(
          drawing,
          tags: 'golden',
          variant: TargetPlatformVariant.only(format.platform),
          (tester) async {
            format.apply(tester);
            final h = ImportHarness(
              picks: [for (final name in picks) ImportHarness.file(name)],
              engine: engine,
              theme: theme,
            );
            await h.open(tester, locale: const Locale('fr'));
            await prepare(tester, h);
            await ImportHarness.settle(tester);
            await expectLater(
              name == 'import-plusieurs' || name == 'import-resultat'
                  ? find.byType(BatchImportScreen)
                  : find.byType(ScoreUploadScreen),
              matchesGoldenFile('goldens/$drawing.png'),
            );
            await tester.pumpWidget(const SizedBox());
          },
        );
      }
    }
  }
}

/// Reads the titles of the drawings, one file after the other.
class _NamedScores extends FakeNotationEngine {
  static const _titles = [
    'Valse du dimanche',
    'Petit matin',
    'Prélude en mi mineur',
    'Ritournelle',
    null,
  ];
  var _read = 0;

  @override
  Future<ValidationOutcome> validate(_) async => ValidationOutcome(
    summary: ImportHarness.summary(title: _titles[_read++ % _titles.length]),
  );
}
