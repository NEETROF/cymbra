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

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/components/side_list.dart';
import 'package:music/l10n/gen/app_localizations_en.dart';
import 'package:music/screens/credits_screen.dart';
import 'package:music/screens/licenses_screen.dart';
import 'package:music/services/bundled_credits.dart';
import 'package:music/state/drums_access.dart';
import 'package:music/state/included_scores.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/state/software_licences.dart';

import '../support/settings_harness.dart';

final _l10n = AppLocalizationsEn();

final _projects = [
  (name: 'alpha', texts: ['Text of alpha']),
  (name: 'beta', texts: ['One', 'Two']),
];

void main() {
  group('credits', () {
    test('every piece shipped has its licence', () {
      final files = Directory('assets/scores')
          .listSync(recursive: true)
          .whereType<File>()
          .map((file) => file.path)
          .where((path) => path.endsWith('.musicxml'));
      expect(bundledPieceLicences.keys, unorderedEquals(files));
    });

    for (final size in [desktopSize, phoneSize]) {
      testWidgets('for a guest, the pieces, sounds and software ($size)', (
        tester,
      ) async {
        final c = await pumpAccountPage(
          tester,
          const CreditsScreen(),
          guest: true,
          size: size,
          overrides: [drumsEnabledProvider.overrideWithValue(true)],
        );
        final phone = size == phoneSize;
        Future<void> open(String group) async {
          if (!phone) return;
          await tester.tap(
            find.descendant(
              of: find.byWidgetPredicate((w) => w is SideListLayout),
              matching: find.text(group),
            ),
          );
          await tester.pumpAndSettle();
        }

        final pieces = [...c.read(scoreCatalogProvider), ...lessonOnlyPieces];
        for (final piece in pieces) {
          await open(
            piece.instrument == ScoreInstrument.percussion
                ? _l10n.instrumentDrums
                : _l10n.instrumentKeyboard,
          );
          // A lesson may use a shorter version of an included piece.
          final title = piece.displayTitle(_l10n);
          final versions = pieces.where((p) => p.displayTitle(_l10n) == title);
          expect(find.text(title), findsNWidgets(versions.length));
        }
        await open(_l10n.creditsSoundsShort);
        expect(find.text(_l10n.creditsDrumKitBy), findsOneWidget);
        expect(find.text(_l10n.creditsOtherSounds), findsOneWidget);
        await open(_l10n.creditsSoftware);
        await tapKey(tester, 'credits-software');
        expect(find.byType(LicensesScreen), findsOneWidget);
      });
    }

    testWidgets('no card for the drums while they are off', (tester) async {
      await pumpAccountPage(
        tester,
        const CreditsScreen(),
        overrides: [drumsEnabledProvider.overrideWithValue(false)],
      );
      expect(find.text(_l10n.creditsDrumPieces), findsNothing);
      expect(find.text(_l10n.creditsPianoPieces), findsOneWidget);
    });
  });

  group('licences', () {
    for (final size in [desktopSize, phoneSize]) {
      testWidgets('the list, and the texts of the current one ($size)', (
        tester,
      ) async {
        await pumpAccountPage(
          tester,
          const LicensesScreen(),
          size: size,
          overrides: [
            softwareLicencesProvider.overrideWith((_) async => _projects),
          ],
        );
        expect(find.text('Text of alpha'), findsOneWidget);
        expect(find.text(_l10n.licensesCount(2)), findsOneWidget);
        await tester.tap(find.text('beta'));
        await tester.pumpAndSettle();
        expect(find.text('Text of alpha'), findsNothing);
        expect(find.text('One'), findsOneWidget);
        expect(find.text('Two'), findsOneWidget);
      });
    }

    testWidgets('a list that cannot be read is told', (tester) async {
      await pumpAccountPage(
        tester,
        const LicensesScreen(),
        overrides: [
          softwareLicencesProvider.overrideWith(
            (_) async => throw StateError('boom'),
          ),
        ],
      );
      expect(find.text(_l10n.licensesError), findsOneWidget);
    });

    testWidgets('clear of the camera on the side', (tester) async {
      tester.view.padding = const FakeViewPadding(left: 44, right: 44);
      addTearDown(tester.view.resetPadding);
      await pumpAccountPage(
        tester,
        const LicensesScreen(),
        size: phoneSize,
        overrides: [
          softwareLicencesProvider.overrideWith((_) async => _projects),
        ],
      );
      expect(tester.getTopLeft(find.text('alpha').first).dx, greaterThan(44));
    });

    testWidgets('projects are merged by name, in order', (tester) async {
      LicenseRegistry.reset();
      addTearDown(LicenseRegistry.reset);
      LicenseRegistry.addLicense(
        () => Stream.fromIterable(const [
          LicenseEntryWithLineBreaks(['zeta', 'Alpha'], 'shared'),
          LicenseEntryWithLineBreaks(['zeta'], 'own'),
          LicenseEntryWithLineBreaks(['zeta'], 'own'),
        ]),
      );
      final c = await pumpAccountPage(tester, const LicensesScreen());
      final projects = await tester.runAsync(
        () => c.read(softwareLicencesProvider.future),
      );
      expect(projects!.map((p) => p.name), ['Alpha', 'zeta']);
      expect(projects.last.texts, ['shared', 'own']);
    });

    test('the usual licences are named, the others are not guessed', () {
      String read(String path) => File(path).readAsStringSync();
      expect(
        licenceName(read('assets/fonts/OFL.txt')),
        'SIL Open Font License 1.1',
      );
      expect(
        licenceName(read('assets/soundfonts/FluidR3Drums-LICENSE-MIT.txt')),
        'MIT License',
      );
      expect(
        licenceName('Apache License\n  Version 2.0, January 2004'),
        'Apache License 2.0',
      );
      expect(
        licenceName('Mozilla Public License Version 2.0'),
        'Mozilla Public License 2.0',
      );
      const bsd = 'Redistribution and use in source and binary forms';
      expect(licenceName(bsd), 'BSD 2-Clause');
      expect(licenceName('$bsd. Neither the name of X'), 'BSD 3-Clause');
      expect(
        licenceName(
          'Permission to use, copy, modify, and/or distribute this software',
        ),
        'ISC License',
      );
      expect(licenceName('Do what you want'), isNull);
    });
  });
}
