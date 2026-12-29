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
import 'package:music/components/sign_bubble.dart';
import 'package:music/painters/partition_painter.dart';
import 'package:music/painters/staff_hit_index.dart';
import 'package:music/painters/staff_painter.dart';
import 'package:music/screens/notation_glossary_screen.dart';
import 'package:music/state/player_data.dart';

import '../support/notation_fakes.dart';
import '../support/player_harness.dart';

void main() {
  final bubble = find.byType(SignBubble);

  /// Where the first [kind] of the sheet is.
  Rect sign(WidgetTester t, SymbolKind kind) {
    final paint = find.byWidgetPredicate(
      (w) =>
          w is CustomPaint &&
          (w.painter is StaffPainter || w.painter is PartitionPainter),
    );
    final hits = switch (t.widget<CustomPaint>(paint.first).painter) {
      StaffPainter(:final hitIndex) => hitIndex!,
      PartitionPainter(:final hitIndex) => hitIndex!,
      _ => throw StateError('no sheet'),
    };
    return hits.entries
        .firstWhere((e) => e.descriptor.kind == kind)
        .region
        .shift(t.getTopLeft(paint.first));
  }

  Finder ring() => find.byWidgetPredicate(
    (w) => w is CustomPaint && w.painter is SignMarkPainter,
  );

  for (final mode in [RenderMode.staff, RenderMode.partition]) {
    for (final size in [const Size(1400, 900), const Size(956, 440)]) {
      testWidgets('a sign is explained, its bar heard: ${mode.name} $size', (
        t,
      ) async {
        final h = PlayerHarness(t);
        await h.open(size: size);
        h.player.setMode(mode);
        await h.settle(12);
        final note = sign(t, SymbolKind.note);
        await t.longPressAt(note.center);
        await h.settle(2);
        final card = t.getRect(bubble);
        expect((Offset.zero & size).contains(card.topLeft), isTrue);
        expect((Offset.zero & size).contains(card.bottomRight), isTrue);
        expect(card.contains(note.center), isFalse);

        final first = h.data.notes.first;
        final before = h.audio.noteOns.length;
        await h.tap('help-listen');
        await t.pump(const Duration(seconds: 4));
        expect(
          h.audio.noteOns.skip(before).map((n) => n.pitch),
          contains(first.pitch),
        );
        expect(h.data.isPlaying, isFalse);

        await h.tap('help-all-signs');
        expect(bubble, findsNothing);
        expect(find.byType(NotationGlossaryScreen), findsOneWidget);
        await h.close();
      });
    }
  }

  for (final mode in [RenderMode.staff, RenderMode.partition]) {
    testWidgets('the piece pauses while a sign is explained: ${mode.name}', (
      t,
    ) async {
      final h = PlayerHarness(t);
      await h.open();
      h.player.setMode(mode);
      h.player.setPlaying(true);
      await h.settle(4);
      expect(h.data.isPlaying, isTrue);
      await t.longPressAt(sign(t, SymbolKind.clef).center);
      await h.settle(2);
      expect(bubble, findsOneWidget);
      expect(h.data.isPlaying, isFalse);
      expect(ring(), findsWidgets);
      await h.tap('notation-help-close');
      expect(h.data.isPlaying, isFalse);
      await h.close();
    });
  }

  testWidgets('the circle over an open hi-hat explains itself', (t) async {
    final h = PlayerHarness(t);
    await h.open(document: sampleOpenGrooveDocument());
    for (final mode in [RenderMode.staff, RenderMode.partition]) {
      h.player.setMode(mode);
      await h.settle(12);
      await t.longPressAt(sign(t, SymbolKind.openHiHat).center);
      await h.settle(2);
      expect(find.text('Open hi-hat'), findsOneWidget, reason: mode.name);
      await h.tap('notation-help-close');
    }
    await h.close();
  });

  testWidgets('a sign gone behind the clef no longer answers', (t) async {
    final h = PlayerHarness(t);
    await h.open(document: sampleOpenGrooveDocument());
    h.player.setMode(RenderMode.staff);
    await h.settle(12);
    final ahead = sign(t, SymbolKind.openHiHat);
    h.player
      ..toggleWaitMode()
      ..startPlayback();
    // Far enough for the mark to have left the sheet by the left.
    while (h.data.elapsedMs < 3000) {
      h.player.advance(20);
    }
    h.player.setPlaying(false);
    await h.settle();
    expect(() => sign(t, SymbolKind.openHiHat), throwsStateError);
    await t.longPressAt(ahead.center);
    await h.settle(2);
    expect(find.text('Open hi-hat'), findsNothing);
    await h.close();
  });
}
