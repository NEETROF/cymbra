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
import 'package:music/painters/partition_painter.dart';
import 'package:music/screens/player_screen.dart';
import 'package:music/services/audio_service.dart';
import 'package:music/services/midi_service.dart';
import 'package:music/services/notation_engine.dart';
import 'package:music/services/score_asset_source.dart';
import 'package:music/state/player_data.dart';
import 'package:music/state/player_notifier.dart';
import 'package:music/state/score_catalog.dart';

import '../support/fakes.dart';
import '../support/localized.dart';
import '../support/notation_fakes.dart';

const _entry = CatalogEntry(
  id: 'tall',
  title: 'Tall Piece',
  composer: 'Tester',
  assetPath: 'assets/scores/beginner/tall.musicxml',
  level: PracticeLevel.beginner,
);

// The main (scrolling) engraving canvas.
Finder _partitionPaint() => find.byKey(const Key('partition-canvas'));

void main() {
  testWidgets('a line already played is replaced by the next one to come', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1400, 900));
    final container = ProviderContainer(
      overrides: [
        scoreCatalogProvider.overrideWithValue(const [_entry]),
        scoreAssetSourceProvider.overrideWithValue(FakeScoreAssetSource()),
        notationEngineProvider.overrideWithValue(
          FakeNotationEngine(document: tallDocument(24)),
        ),
        midiServiceProvider.overrideWithValue(FakeMidiService()),
        scoreSourceProvider.overrideWithValue(FakeScoreSource()),
        audioServiceProvider.overrideWithValue(RecordingAudioService()),
      ],
    );
    container.read(selectedScoreProvider.notifier).select(_entry);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: localizedApp(const PlayerScreen()),
      ),
    );
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    final notifier = container.read(playerProvider.notifier);
    notifier.setMode(RenderMode.partition);
    notifier.toggleWaitMode(); // off, so the playhead advances freely
    await tester.pump();

    PartitionPainter painter() =>
        tester.widget<CustomPaint>(_partitionPaint()).painter!
            as PartitionPainter;
    List<int> lines() => [for (final l in painter().page!) l.system];
    double lineTop(int row) => painter().page![row].top - painter().viewTop!;

    final first = lines();
    expect(first, [for (var i = 0; i < first.length; i++) i]);
    expect(first.length, greaterThanOrEqualTo(2));
    final tops = [for (var i = 0; i < first.length; i++) lineTop(i)];

    notifier.togglePlay(); // play
    // 50ms steps: the ticker guard ignores dt >= 100ms, so advance with small steps.
    for (var i = 0; i < 400 && lines().first == 0; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    // The first line is played: the one after the last takes its place, and no
    // line moves.
    expect(lines(), [first.length, ...first.skip(1)]);
    expect(painter().page!.first.coming, isTrue);
    expect([for (var i = 0; i < first.length; i++) lineTop(i)], tops);

    // Paused, the page stays; scrolling then goes through the whole score.
    notifier.setPlaying(false);
    await tester.pump();
    expect(lines().first, first.length);
    await tester.dragFrom(const Offset(700, 500), const Offset(0, -80));
    await tester.pump();
    expect(painter().page, isNull);

    notifier.setPlaying(true);
    await tester.pump(const Duration(milliseconds: 20));
    expect(painter().page, isNotNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    container.dispose();
  });
}
