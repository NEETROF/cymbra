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
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/components/ornament_explanation.dart';
import 'package:music/components/tour_step.dart';
import 'package:music/painters/partition_painter.dart';
import 'package:music/painters/staff_hit_index.dart';
import 'package:music/painters/staff_painter.dart';
import 'package:music/screens/notation_glossary_screen.dart';
import 'package:music/src/rust/api/musicxml.dart';
import 'package:music/state/coaching_notifier.dart';
import 'package:music/state/new_ornaments.dart';
import 'package:music/state/player_data.dart';
import 'package:music/theme/redesign_theme.dart';

import '../support/localized.dart';
import '../support/ornament_fakes.dart';
import '../support/player_harness.dart';

/// A player whose pieces open directly, to whom no sign was explained.
final _noSignSeen = {
  for (final MapEntry(:key, :value) in kSettingsSeen.entries)
    if (!key.contains('ornament')) key: value,
};

void main() {
  final window = find.byType(OrnamentWindow);
  final bubble = find.byType(OrnamentBubble);

  OrnamentWindow shown(WidgetTester t) => t.widget(window);

  /// The staff or the page, and its zones.
  (Finder, StaffHitIndex) sheet(WidgetTester t) {
    final finder = find.byWidgetPredicate(
      (w) =>
          w is CustomPaint &&
          (w.painter is StaffPainter || w.painter is PartitionPainter),
    );
    return (
      finder.first,
      switch (t.widget<CustomPaint>(finder.first).painter) {
        final StaffPainter painter => painter.hitIndex!,
        final PartitionPainter painter => painter.hitIndex!,
        _ => throw StateError('no sheet'),
      },
    );
  }

  Rect sign(WidgetTester t) {
    final (finder, hits) = sheet(t);
    return hits.entries
        .singleWhere((e) => e.descriptor is OrnamentSymbol)
        .region
        .shift(t.getTopLeft(finder));
  }

  group('before a piece with a new sign', () {
    testWidgets('it is explained, then the piece is ready', (t) async {
      final h = PlayerHarness(t);
      await h.open(document: trillDocument(), stored: _noSignSeen);
      expect(shown(t).title, 'A new sign in this piece');
      expect(
        find.descendant(of: window, matching: find.text('Trill')),
        findsOneWidget,
      );
      expect(
        find.text('Quickly alternate F# and G for the whole note.'),
        findsOneWidget,
      );
      expect(h.data.armed, isFalse);

      // Neither the player nor a key on the computer reaches the piece.
      await t.sendKeyEvent(LogicalKeyboardKey.space);
      await h.settle();
      expect(h.data.isPlaying, isFalse);

      await h.tap('ornament-understood');
      expect(window, findsNothing);
      expect(h.data.armed, isTrue);
      expect(h.prefs.store[CoachHint.ornamentTrill.prefsKey], 'true');
      expect(h.prefs.store[CoachHint.ornamentMordent.prefsKey], isNull);
      await h.close();
    });

    testWidgets('no window for a sign already explained', (t) async {
      final h = PlayerHarness(t);
      await h.open(document: trillDocument());
      expect(window, findsNothing);
      expect(h.data.armed, isTrue);
      await h.close();
    });

    testWidgets('leaving it unread keeps it for the next time', (t) async {
      final h = PlayerHarness(t);
      await h.open(document: trillDocument(), stored: _noSignSeen);
      expect(window, findsOneWidget);
      await h.close();
      expect(h.prefs.store[CoachHint.ornamentTrill.prefsKey], isNull);
    });

    testWidgets('three signs come two at a time, the trill first', (t) async {
      final h = PlayerHarness(t);
      await h.open(
        document: ornamentsDocument(const [
          OrnamentKind.turn,
          OrnamentKind.mordent,
          OrnamentKind.trill,
          OrnamentKind.trill,
        ]),
        stored: _noSignSeen,
      );
      expect(shown(t).title, 'Two new signs in this piece');
      expect(shown(t).ornaments.map((o) => o.kind), [
        OrnamentKind.trill,
        OrnamentKind.mordent,
      ]);
      await h.tap('ornament-understood');
      expect(shown(t).title, 'A new sign in this piece');
      expect(shown(t).ornaments.single.kind, OrnamentKind.turn);
      expect(h.data.armed, isFalse);
      await h.tap('ornament-understood');
      expect(window, findsNothing);
      expect(h.data.armed, isTrue);
      await h.close();
    });

    testWidgets('it comes before the settings and before the tour', (t) async {
      final h = PlayerHarness(t);
      await h.open(document: trillDocument(), stored: const {});
      expect(window, findsOneWidget);
      expect(find.byKey(const Key('play-settings-done')), findsNothing);
      await h.tap('ornament-understood');
      expect(find.byKey(const Key('play-settings-done')), findsOneWidget);
      await h.close();

      final second = PlayerHarness(t);
      await second.open(
        document: trillDocument(),
        stored: {..._noSignSeen}..remove(CoachHint.playerTour.prefsKey),
      );
      expect(window, findsOneWidget);
      expect(find.byType(TourStep), findsNothing);
      await second.tap('ornament-understood');
      expect(window, findsNothing);
      expect(find.byType(TourStep), findsOneWidget);
      await second.close();
    });

    testWidgets('listening plays the ornament alone, without a keyboard', (
      t,
    ) async {
      final h = PlayerHarness(t);
      await h.open(document: trillDocument(), stored: _noSignSeen, port: null);
      final before = h.audio.noteOns.length;
      await h.tap('ornament-listen-trill');
      await t.pump(const Duration(seconds: 2));
      final heard = h.audio.noteOns.skip(before).map((n) => n.pitch).toList();
      expect(heard.take(4), [78, 79, 78, 79]);
      expect(heard.toSet(), {78, 79});
      expect(h.data.isPlaying, isFalse);
      await h.close();
    });

    testWidgets('it fits a small phone, with large text too', (t) async {
      final h = PlayerHarness(t);
      await h.open(
        document: ornamentsDocument(const [
          OrnamentKind.trill,
          OrnamentKind.lowerMordent,
        ]),
        stored: _noSignSeen,
        size: const Size(667, 375),
      );
      expect(t.takeException(), isNull);
      expect(t.getRect(window).bottom, lessThanOrEqualTo(375));

      // Alone: the bar of the player is not made for a text this large.
      final OrnamentWindow(:title, :ornaments, :copyOf, :nameOf, :words) =
          shown(t);
      final copies = {for (final o in ornaments) o: copyOf(o)};
      final names = {
        for (final o in ornaments)
          for (final note in [o.note, ...o.neighbours]) note: nameOf(note),
      };
      var understood = false;
      await t.pumpWidget(
        localizedApp(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(667, 375),
              textScaler: TextScaler.linear(2),
            ),
            child: UncontrolledProviderScope(
              container: h.container,
              child: RedesignTheme(
                child: Center(
                  child: OrnamentWindow(
                    title: title,
                    ornaments: ornaments,
                    copyOf: (ornament) => copies[ornament]!,
                    nameOf: (note) => names[note]!,
                    words: words,
                    onListen: (_) {},
                    onUnderstood: () => understood = true,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await t.pump();
      expect(t.takeException(), isNull);
      await t.ensureVisible(find.byKey(const Key('ornament-understood')));
      await t.pump();
      await t.tap(find.byKey(const Key('ornament-understood')));
      expect(understood, isTrue);
      await h.close();
    });
  });

  group('a long press on the sign', () {
    Future<PlayerHarness> atTheTrill(
      WidgetTester t, {
      RenderMode mode = RenderMode.staff,
      Size size = const Size(1400, 900),
    }) async {
      final h = PlayerHarness(t);
      await h.open(document: trillDocument(), size: size);
      h.player.setMode(mode);
      await h.settle(12);
      return h;
    }

    for (final mode in [RenderMode.staff, RenderMode.partition]) {
      testWidgets('explains it in ${mode.name}, again and again', (t) async {
        final h = await atTheTrill(t, mode: mode);
        for (var i = 0; i < 2; i++) {
          await t.longPressAt(sign(t).center);
          await h.settle(2);
          expect(bubble, findsOneWidget, reason: '$i');
          expect(
            find.text('Quickly alternate F# and G for the whole note.'),
            findsOneWidget,
          );
          // Beside the sign, which stays in sight.
          expect(t.getRect(bubble).overlaps(sign(t)), isFalse);
          await h.tap('notation-help-close');
          expect(bubble, findsNothing);
        }
        await h.close();
      });

      testWidgets('the sign is over its note in ${mode.name}', (t) async {
        final h = await atTheTrill(t, mode: mode);
        final (finder, hits) = sheet(t);
        final region = hits.entries
            .singleWhere((e) => e.descriptor is OrnamentSymbol)
            .region;
        final note = hits.entries.firstWhere(
          (e) => switch (e.descriptor) {
            NoteSymbol(:final pitch) => pitch == 78,
            _ => false,
          },
        );
        expect(region.bottom, lessThan(note.region.top));
        expect(region.center.dx, closeTo(note.region.center.dx, 8));
        expect(region.top, greaterThanOrEqualTo(0));
        expect((Offset.zero & t.getSize(finder)).contains(region.center), true);
        await h.close();
      });
    }

    for (final mode in [RenderMode.staff, RenderMode.partition]) {
      testWidgets('a small note is explained in ${mode.name}', (t) async {
        final h = PlayerHarness(t);
        await h.open(document: graceNoteDocument(), locale: const Locale('fr'));
        h.player.setMode(mode);
        await h.settle(12);
        final (finder, hits) = sheet(t);
        final small = hits.entries.singleWhere(
          (e) => switch (e.descriptor) {
            NoteSymbol(:final isGrace) => isGrace,
            _ => false,
          },
        );
        await t.longPressAt(small.region.shift(t.getTopLeft(finder)).center);
        await h.settle(2);
        expect(find.text('Appoggiature (Si4)'), findsOneWidget);
        expect(find.textContaining('Elle est facultative'), findsOneWidget);
        await h.close();
      });
    }

    testWidgets('pauses the piece', (t) async {
      final h = await atTheTrill(t);
      h.player.setPlaying(true);
      await h.settle(2);
      expect(h.data.isPlaying, isTrue);
      await t.longPressAt(sign(t).center);
      await h.settle(2);
      expect(bubble, findsOneWidget);
      expect(h.data.isPlaying, isFalse);
      await h.close();
    });

    testWidgets('plays it, closes beside it, and leads to the list', (t) async {
      final h = await atTheTrill(t, size: const Size(956, 440));
      await t.longPressAt(sign(t).center);
      await h.settle(2);
      final before = h.audio.noteOns.length;
      await h.tap('help-listen');
      await t.pump(const Duration(seconds: 2));
      expect(h.audio.noteOns.skip(before).map((n) => n.pitch).toSet(), {
        78,
        79,
      });

      final rect = t.getRect(bubble);
      expect((Offset.zero & const Size(956, 440)).contains(rect.topLeft), true);
      expect(rect.bottom, lessThanOrEqualTo(440));
      await t.tapAt(rect.bottomLeft + const Offset(-20, 10));
      await h.settle();
      expect(bubble, findsNothing);

      await t.longPressAt(sign(t).center);
      await h.settle(2);
      await h.tap('help-all-signs');
      expect(bubble, findsNothing);
      expect(find.byType(NotationGlossaryScreen), findsOneWidget);
      await h.close();
    });
  });

  test('two signs at most in a window', () => expect(NewOrnaments.atOnce, 2));
}
