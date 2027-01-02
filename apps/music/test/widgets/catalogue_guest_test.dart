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
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/painters/rising_notes_painter.dart';
import 'package:music/screens/app_shell.dart';
import 'package:music/state/app_area.dart';
import 'package:music/state/instrument_context.dart';
import 'package:music/widgets/catalogue_guest.dart';

import '../support/drawn_catalogue.dart';
import '../support/hub_harness.dart';
import '../support/localized.dart';

/// The catalogue without an account, in the whole window with its menu.
///
/// Drawings: `Refonte-catalogue-sans-compte-petit-*`.
Future<AppLocalizations> _pump(
  WidgetTester tester,
  Size size, {
  EdgeInsets inset = EdgeInsets.zero,
  Locale locale = const Locale('fr'),
  bool drums = false,
}) async {
  // Nothing stays from the window before.
  await tester.pumpWidget(const SizedBox());
  final padding = FakeViewPadding(
    left: inset.left,
    top: inset.top,
    right: inset.right,
    bottom: inset.bottom,
  );
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1
    ..padding = padding
    ..viewPadding = padding;
  addTearDown(tester.view.reset);
  final container = hubContainer(
    catalog: FakeHubCatalog(drums ? drawnBeats : drawnPieces),
    signedIn: false,
    instrument: drums ? AppInstrument.drums : AppInstrument.keyboard,
  );
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: localizedApp(const AppShell(), locale: locale),
    ),
  );
  await settleHub(tester);
  container.read(currentAreaProvider.notifier).select(AppArea.catalogue);
  await settleHub(tester);
  addTearDown(() => tester.pumpWidget(const SizedBox()));
  return lookupAppLocalizations(locale);
}

Finder _in(Finder finder) =>
    find.descendant(of: find.byType(CatalogueGuest), matching: finder);

Finder get _notes => _in(
  find.byWidgetPredicate(
    (w) => w is CustomPaint && w.painter is RisingNotesPainter,
  ),
);

void main() {
  const windows = [
    ('a small phone', Size(640, 360), EdgeInsets.zero),
    ('a phone without a notch', Size(667, 375), EdgeInsets.zero),
    ('a common phone', Size(844, 390), EdgeInsets.fromLTRB(47, 0, 47, 21)),
    ('a small tablet', Size(960, 600), EdgeInsets.only(top: 24)),
    ('a tablet of 1024 points', Size(1024, 768), EdgeInsets.only(top: 24)),
    ('a tablet of 1133 points', Size(1133, 744), EdgeInsets.only(top: 24)),
  ];
  for (final (name, size, inset) in windows) {
    for (final drums in [false, true]) {
      testWidgets(
        'the words of the offer are whole on $name, ${drums ? 'drums' : 'piano'}',
        (tester) async {
          for (final locale in AppLocalizations.supportedLocales) {
            final l10n = await _pump(
              tester,
              size,
              inset: inset,
              locale: locale,
              drums: drums,
            );
            final compact = size.shortestSide < 600;
            final what = _in(
              find.text(
                drums ? l10n.catalogueGuestDrums : l10n.catalogueGuestPiano,
              ),
            );
            final then = _in(
              find.text(
                compact
                    ? l10n.catalogueGuestScoresShort
                    : l10n.catalogueGuestScores,
              ),
            );
            final button = tester.getRect(
              _in(find.byKey(const Key('hub-create-account'))),
            );
            expect(
              tester.getRect(then).bottom,
              lessThanOrEqualTo(button.top),
              reason: '$locale',
            );
            expect(
              tester.getRect(what).bottom,
              lessThanOrEqualTo(tester.getRect(then).top),
              reason: '$locale',
            );
            // The title is on one line, above the pieces.
            final title = tester.getSize(_in(find.text(l10n.catalogueTitle)));
            expect(
              title.height,
              lessThan(compact ? 40 : 62),
              reason: '$locale',
            );
            await tester.pumpWidget(const SizedBox());
          }
        },
      );
    }
  }

  testWidgets('the notes give way to the words, not the reverse', (
    tester,
  ) async {
    await _pump(tester, const Size(640, 360));
    expect(_notes, findsNothing);
    await _pump(tester, const Size(1024, 768));
    expect(_notes, findsOneWidget);
  });

  testWidgets('the count stands under the title when there is little room', (
    tester,
  ) async {
    for (final (size, under) in const [
      (Size(1024, 768), true),
      (Size(1400, 1040), false),
    ]) {
      final l10n = await _pump(tester, size);
      final title = tester.getRect(_in(find.text(l10n.catalogueTitle)));
      final count = tester.getRect(_in(find.text(l10n.catalogueIncluded(5))));
      expect(count.top >= title.bottom, under, reason: '$size');
    }
  });

  test('the offer keeps its drawn width while the pieces have the room', () {
    expect(offerWidthBeside(1124, compact: false), kOfferWidth);
    expect(offerWidthBeside(700, compact: false), closeTo(294, .1));
    expect(offerWidthBeside(734, compact: true), 270);
    expect(offerWidthBeside(530, compact: true), closeTo(233.2, .1));
  });
}
