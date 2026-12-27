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
import 'package:music/components/player_controls.dart';
import 'package:music/painters/partition_painter.dart';
import 'package:music/painters/staff_painter.dart';
import 'package:music/painters/synthesia_painter.dart';
import 'package:music/screens/player_screen.dart';
import 'package:music/services/audio_service.dart';
import 'package:music/services/midi_service.dart';
import 'package:music/services/notation_engine.dart';
import 'package:music/services/score_asset_source.dart';
import 'package:music/src/rust/api/musicxml.dart' show ScoreDocument;
import 'package:music/state/player_data.dart';
import 'package:music/state/player_notifier.dart';
import 'package:music/state/score_catalog.dart';

import '../support/fakes.dart';
import '../support/localized.dart';
import '../support/notation_fakes.dart';
import '../support/tempo_fixtures.dart';

const _entry = CatalogEntry(
  id: 'sample',
  title: 'Sample Piece',
  composer: 'Tester',
  assetPath: 'assets/scores/beginner/sample.musicxml',
  level: PracticeLevel.beginner,
);

Future<ProviderContainer> _pumpPlayer(
  WidgetTester tester, {
  bool select = true,
  ScoreDocument? document,
}) async {
  await tester.binding.setSurfaceSize(const Size(1400, 900));
  final container = ProviderContainer(
    overrides: [
      scoreCatalogProvider.overrideWithValue(const [_entry]),
      scoreAssetSourceProvider.overrideWithValue(FakeScoreAssetSource()),
      notationEngineProvider.overrideWithValue(
        FakeNotationEngine(document: document),
      ),
      midiServiceProvider.overrideWithValue(FakeMidiService()),
      scoreSourceProvider.overrideWithValue(FakeScoreSource()),
      audioServiceProvider.overrideWithValue(RecordingAudioService()),
    ],
  );
  if (select) container.read(selectedScoreProvider.notifier).select(_entry);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: localizedApp(const PlayerScreen()),
    ),
  );
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  // A loaded score now opens the settings of the first time — dismiss it (Validate)
  // so the tests below can interact with the player underneath.
  if (select) {
    final validate = find.byKey(const Key('play-settings-done'));
    if (validate.evaluate().isNotEmpty) {
      await tester.tap(validate);
      // Fixed pumps (not pumpAndSettle — the player ticker never settles).
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }
  }
  return container;
}

/// Unmounts the player and disposes the container so the notifier's MIDI poll
/// timer is cancelled (otherwise the test ends with a pending timer).
Future<void> _teardown(WidgetTester tester, ProviderContainer container) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump();
  container.dispose();
}

void main() {
  testWidgets('loads the selected score and derives its playback', (
    tester,
  ) async {
    final container = await _pumpPlayer(tester);
    final data = container.read(playerProvider);

    expect(data.title, 'Sample'); // sample document title
    expect(data.notes, isNotEmpty); // derived from the MusicXML, not the demo
    expect(data.score, isNull); // demo score not used
    expect(find.text('Sample'), findsOneWidget);
    await _teardown(tester, container);
  });

  testWidgets('Partition mode renders the engraved grand staff', (
    tester,
  ) async {
    final container = await _pumpPlayer(tester);

    container.read(playerProvider.notifier).setMode(RenderMode.partition);
    await tester.pump();

    final painter = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.painter)
        .whereType<PartitionPainter>()
        .first;
    expect(painter.document.staves, 2);
    expect(painter.systems, isNotEmpty);

    expect(find.byType(ViewSwitch<RenderMode>), findsOneWidget);
    await _teardown(tester, container);
  });

  testWidgets('all three render modes are offered', (tester) async {
    final container = await _pumpPlayer(tester);
    expect(find.text('Cascade'), findsOneWidget);
    expect(find.text('Staff'), findsOneWidget);
    expect(find.text('Partition'), findsOneWidget);
    await _teardown(tester, container);
  });

  testWidgets('with no selection the demo score still loads', (tester) async {
    final container = await _pumpPlayer(tester, select: false);
    final data = container.read(playerProvider);
    expect(data.score, isNotNull); // fell back to the demo
    expect(data.notes, isNotEmpty);
    await _teardown(tester, container);
  });

  group('hand selection', () {
    T painterOf<T>(WidgetTester tester) => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.painter)
        .whereType<T>()
        .first;

    testWidgets('Staff and Cascade exclude the unselected hand', (
      tester,
    ) async {
      final container = await _pumpPlayer(tester);
      final notifier = container.read(playerProvider.notifier);

      // Both: the painter sees the left-hand (staff 2) note.
      notifier.setMode(RenderMode.staff);
      await tester.pump();
      expect(
        painterOf<StaffPainter>(tester).notes.any((n) => n.staff >= 2),
        isTrue,
      );

      // Right: only staff-1 notes reach the painters, in every time-based mode.
      notifier.setSelectedHands(Hand.right);
      await tester.pump();
      final staff = painterOf<StaffPainter>(tester);
      expect(staff.notes, isNotEmpty);
      expect(staff.notes.every((n) => n.staff == 1), isTrue);

      notifier.setMode(RenderMode.synthesia);
      await tester.pump();
      final synth = painterOf<SynthesiaPainter>(tester);
      expect(synth.notes, isNotEmpty);
      expect(synth.notes.every((n) => n.staff == 1), isTrue);

      // Partition collapses to a single staff via the selection it is handed.
      notifier.setMode(RenderMode.partition);
      await tester.pump();
      expect(painterOf<PartitionPainter>(tester).selectedHands, Hand.right);
      await _teardown(tester, container);
    });
  });

  testWidgets('the tempo follows the score without moving anything', (
    tester,
  ) async {
    // 120 for two quarters, then 60: three digits, then two.
    final container = await _pumpPlayer(
      tester,
      document: tempoFixtureDocument('change-inside-bar'),
    );
    final notifier = container.read(playerProvider.notifier);
    final chip = find.byKey(const Key('speed'));

    Future<void> playUntil(double ms) async {
      for (
        var i = 0;
        i < 200 && container.read(playerProvider).referenceMs < ms;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    if (container.read(playerProvider).waitMode) notifier.toggleWaitMode();
    notifier.startPlayback();
    await playUntil(500);
    expect(
      find.bySemanticsLabel(RegExp('120 beats per minute')),
      findsOneWidget,
    );
    final before = tester.getRect(chip);

    await playUntil(1200);
    expect(
      find.bySemanticsLabel(RegExp(r'\b60 beats per minute')),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel(RegExp('120 beats per minute')), findsNothing);
    expect(tester.getRect(chip), before);
    await _teardown(tester, container);
  });
}
