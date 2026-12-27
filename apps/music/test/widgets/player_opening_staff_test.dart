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

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:music/components/player_controls.dart';
import 'package:music/painters/staff_painter.dart';
import 'package:music/services/catalog_service.dart';
import 'package:music/services/connectivity_service.dart';
import 'package:music/src/rust/api/musicxml.dart' show Pitch, ScoreDocument;
import 'package:music/state/best_score.dart';
import 'package:music/state/player_data.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/widgets/player_opening.dart';

import '../support/notation_fakes.dart';
import '../support/opening_document.dart';
import '../support/player_harness.dart';
import '../state/music_data_erasure_test.mocks.dart'
    show MockConnectivityService;
import 'player_early_exit_test.mocks.dart';

Pitch _pitch(String step, int octave, [int alter = 0]) =>
    Pitch(step: step, octave: octave, alter: alter);

const _formats = {
  'phone': (Size(956, 440), TargetPlatform.iOS),
  'small phone': (Size(667, 375), TargetPlatform.iOS),
  'tablet': (Size(1376, 1032), TargetPlatform.iOS),
  'small tablet': (Size(1024, 744), TargetPlatform.iOS),
  'computer': (Size(1440, 900), TargetPlatform.macOS),
};

/// What the message of a piece about to start must never touch.
void main() {
  final ready = find.byKey(const Key('opening-ready'));
  final unplugged = find.byKey(const Key('opening-unplugged'));

  final staff = find.byWidgetPredicate(
    (w) => w is CustomPaint && w.painter is StaffPainter,
  );

  /// Where the signs of the staff are on the screen: heads, clefs, stems…
  List<Rect> signs(WidgetTester t) {
    final painter = t.widget<CustomPaint>(staff).painter! as StaffPainter;
    final origin = t.getTopLeft(staff);
    return [
      for (final entry in painter.hitIndex!.entries) entry.region.shift(origin),
    ];
  }

  Future<PlayerHarness> open(
    WidgetTester t, {
    required String format,
    bool plugged = true,
    ScoreDocument? document,
    Locale locale = const Locale('en'),
    double text = 1,
    CatalogEntry piece = kHarnessPiece,
  }) async {
    final (size, platform) = _formats[format]!;
    debugDefaultTargetPlatformOverride = platform;
    t.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(t.platformDispatcher.clearAllTestValues);
    final catalog = MockCatalogService();
    when(
      catalog.fetchScoreBytes(any, ifNoneMatch: anyNamed('ifNoneMatch')),
    ).thenAnswer(
      (_) async =>
          ScoreBytesResult(data: Uint8List(1), etag: 'e', unchanged: false),
    );
    final h = PlayerHarness(t);
    await h.open(
      size: size,
      port: plugged ? 'Piano' : null,
      document: document ?? openingDocument(),
      locale: locale,
      piece: piece,
      overrides: [
        catalogServiceProvider.overrideWithValue(catalog),
        connectivityServiceProvider.overrideWithValue(
          MockConnectivityService(),
        ),
        bestScoreProvider('published').overrideWith((_) async => 45),
      ],
    );
    h.player.setMode(RenderMode.staff);
    await h.settle();
    return h;
  }

  void expectClear(WidgetTester t, Finder message, {String? reason}) {
    expect(t.takeException(), isNull, reason: reason);
    expect(message, findsOneWidget, reason: reason);
    final sheet = t.getRect(staff);
    final row = t.getRect(find.byType(PlayerSheetFoot));
    final drawn = signs(t);
    expect(drawn, isNotEmpty);
    for (final sign in drawn) {
      expect(sign.overlaps(row), isFalse, reason: '$reason: $sign on $row');
    }
    // One beside the other, inside the row.
    final parts = [
      for (final chip in find.byType(ColorToggle).evaluate())
        t.getRect(find.byWidget(chip.widget)),
      for (final text
          in find
              .descendant(of: message, matching: find.byType(Text))
              .evaluate())
        if (text.findAncestorWidgetOfExactType<FilledButton>() == null &&
            text.findAncestorWidgetOfExactType<ElevatedButton>() == null)
          t.getRect(find.byWidget(text.widget)),
      for (final button
          in find
              .descendant(
                of: message,
                matching: find.byWidgetPredicate(
                  (w) => w is ButtonStyleButton || w is IconButton,
                ),
              )
              .evaluate())
        if (button.findAncestorWidgetOfExactType<IconButton>() == null)
          t.getRect(find.byWidget(button.widget)),
    ];
    for (final (i, a) in parts.indexed) {
      expect(a.top, greaterThanOrEqualTo(row.top - .5), reason: reason);
      expect(a.bottom, lessThanOrEqualTo(sheet.bottom + .5), reason: reason);
      expect(a.right, lessThanOrEqualTo(sheet.right), reason: reason);
      for (final b in parts.skip(i + 1)) {
        expect(a.deflate(.5).overlaps(b), isFalse, reason: '$reason: $a on $b');
      }
    }
  }

  for (final format in _formats.keys) {
    for (final plugged in [true, false]) {
      final message = plugged ? ready : unplugged;
      final name = '$format, ${plugged ? 'ready' : 'unplugged'}';

      testWidgets('$name: covers nothing, in every language', (t) async {
        for (final language in ['en', 'fr', 'es', 'it']) {
          final h = await open(
            t,
            format: format,
            plugged: plugged,
            locale: Locale(language),
          );
          expectClear(t, message, reason: language);
          await h.close();
        }
        debugDefaultTargetPlatformOverride = null;
      });

      testWidgets('$name: a chord, the ends of the keyboard, large text', (
        t,
      ) async {
        for (final text in [1.0, 1.3, 2.0]) {
          final h = await open(
            t,
            format: format,
            plugged: plugged,
            text: text,
            locale: const Locale('fr'),
            document: openingDocument(
              low: [_pitch('A', 0), _pitch('C', 1, 1), _pitch('G', 1, 1)],
              high: _pitch('C', 8),
            ),
          );
          // The bar at the top does not take text that large yet; the row under
          // the staff is measured below all the same.
          if (text > 1.3) t.takeException();
          expectClear(t, message, reason: 'text x$text');
          await h.close();
        }
        debugDefaultTargetPlatformOverride = null;
      });
    }
  }

  testWidgets('without the buttons of the hands', (t) async {
    final h = await open(
      t,
      format: 'phone',
      document: sampleFourMeasureDocument(),
    );
    expect(find.byType(ColorToggle), findsNothing);
    expectClear(t, ready);
    await h.close();
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('without the keyboard', (t) async {
    final h = await open(t, format: 'phone', plugged: false);
    h.player.setKeyboardVisible(false);
    await h.settle();
    expect(find.byKey(const Key('onscreen-keyboard')), findsNothing);
    expectClear(t, unplugged);
    // Playing on the screen brings it back, and the message follows.
    await h.tap('opening-on-screen');
    expect(find.byKey(const Key('onscreen-keyboard')), findsOneWidget);
    expectClear(t, ready);
    await h.close();
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('the choice to play on the screen lasts on the other views', (
    t,
  ) async {
    final h = await open(t, format: 'computer', plugged: false);
    await h.tap('opening-on-screen');
    h.player.setMode(RenderMode.synthesia);
    await h.settle();
    expect(ready, findsOneWidget);
    expect(unplugged, findsNothing);
    await h.close();
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('the rhythm of the reading aid stands above it', (t) async {
    final h = await open(t, format: 'phone');
    h.player.setReadingAid(NoteReadingAid.nameAndRhythm);
    await h.settle();
    final card = t.getRect(find.byKey(const Key('reading-aid-figure')));
    expect(card.overlaps(t.getRect(find.byType(PlayerSheetFoot))), isFalse);
    expectClear(t, ready);
    await h.close();
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('the best score takes the place of the sentence', (t) async {
    final h = await open(
      t,
      format: 'computer',
      piece: const CatalogEntry(
        id: 'sample',
        title: 'Sample Piece',
        composer: 'Tester',
        assetPath: 'assets/scores/beginner/sample.musicxml',
        level: PracticeLevel.beginner,
        catalogId: 'published',
      ),
    );
    await h.settle(20);
    expect(find.text('Your best score: 45%'), findsOneWidget);
    expect(find.textContaining('play button'), findsNothing);
    await h.close();
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('the staff does not move when the piece starts', (t) async {
    final h = await open(t, format: 'phone');
    Rect clef() => signs(t).first;
    final before = clef();
    for (final key in h.data.expectedKeys) {
      h.player.noteOn(key);
    }
    await h.settle(2);
    expect(ready, findsNothing);
    expect(clef(), before);
    await h.close();
    debugDefaultTargetPlatformOverride = null;
  });
}
