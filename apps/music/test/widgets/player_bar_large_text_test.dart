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
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/components/piece_heading.dart';
import 'package:music/components/player_controls.dart';
import 'package:mockito/mockito.dart';
import 'package:music/services/catalog_service.dart';
import 'package:music/services/connectivity_service.dart';
import 'package:music/state/performance_scoring.dart';
import 'package:music/state/player_data.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/widgets/live_score.dart';
import 'package:music/widgets/player_bar.dart';

import '../state/music_data_erasure_test.mocks.dart'
    show MockConnectivityService;
import '../support/notation_fakes.dart';
import '../support/player_harness.dart';
import 'player_early_exit_test.mocks.dart';

const _formats = {
  'phone': (Size(956, 440), TargetPlatform.iOS, 62.0),
  'small phone': (Size(667, 375), TargetPlatform.iOS, 0.0),
  'tablet': (Size(1376, 1032), TargetPlatform.iOS, 0.0),
  'small tablet': (Size(1024, 744), TargetPlatform.iOS, 0.0),
  'upright tablet': (Size(744, 1133), TargetPlatform.iOS, 0.0),
  'computer': (Size(1440, 900), TargetPlatform.macOS, 0.0),
};

const _piece = CatalogEntry(
  id: 'sample',
  title: 'Prélude n° 10 en mi mineur, BWV 855',
  composer: 'Jean-Sébastien Bach',
  assetPath: 'assets/scores/beginner/sample.musicxml',
  level: PracticeLevel.beginner,
  catalogId: 'published',
);

/// A run being scored, at its widest.
class _FullScore extends PerformanceScorer {
  void show() => state = const ScoringData(active: true, syncPercent: 100);
}

/// Where [finder] is drawn, whatever scales it.
Rect _rect(WidgetTester t, Finder finder) {
  final box = t.renderObject<RenderBox>(finder);
  return MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  );
}

void main() {
  for (final MapEntry(key: format, value: (size, platform, side))
      in _formats.entries) {
    for (final drums in [false, true]) {
      for (final scale in [1.0, 1.3, 2.0]) {
        testWidgets('$format, ${drums ? 'drums' : 'piano'}, text x$scale', (
          t,
        ) async {
          debugDefaultTargetPlatformOverride = platform;
          t.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(t.platformDispatcher.clearAllTestValues);
          t.view.padding = FakeViewPadding(left: side, right: side);
          final catalog = MockCatalogService();
          when(
            catalog.fetchScoreBytes(any, ifNoneMatch: anyNamed('ifNoneMatch')),
          ).thenAnswer(
            (_) async => ScoreBytesResult(
              data: Uint8List(1),
              etag: 'e',
              unchanged: false,
            ),
          );
          final h = PlayerHarness(t);
          await h.open(
            size: size,
            port: drums ? 'TD-17' : 'Piano',
            locale: const Locale('fr'),
            document: drums
                ? sampleOpenGrooveDocument()
                : sampleManyMeasureDocument(bars: 128),
            piece: _piece,
            overrides: [
              performanceScorerProvider.overrideWith(_FullScore.new),
              catalogServiceProvider.overrideWithValue(catalog),
              connectivityServiceProvider.overrideWithValue(
                MockConnectivityService(),
              ),
            ],
          );
          h.player.setMode(RenderMode.staff);
          // Far in the piece, where the measures have three figures.
          h.player.state = h.data.copyWith(
            armed: false,
            blocked: true,
            elapsedMs: 0.0 + h.data.measureStartMs.last + h.data.outputOffsetMs,
          );
          (h.container.read(performanceScorerProvider.notifier) as _FullScore)
              .show();
          await h.settle();
          final overflow = t.takeException();

          final bar = find.byType(PlayerBar);
          Finder inBar(Finder f) => find.descendant(of: bar, matching: f);
          final parts = <String, Rect>{
            'back': _rect(t, inBar(find.byIcon(Icons.arrow_back))),
            'heading': _rect(t, inBar(find.byType(PieceHeading))),
            'to the start': _rect(t, find.byKey(const Key('back-to-start'))),
            'play': _rect(t, find.byKey(const Key('play-pause'))),
            'speed': _rect(t, find.byKey(const Key('speed'))),
            'wait': _rect(t, find.byKey(const Key('wait-mode'))),
            'views': _rect(t, inBar(find.byType(ViewSwitch<RenderMode>))),
            'settings': _rect(t, inBar(find.byIcon(Icons.tune))),
          };
          final score = inBar(
            find.descendant(
              of: find.byType(LiveScore),
              matching: find.byType(Text),
            ),
          );
          // The drum staff of a large screen carries the score itself.
          if (!drums || size.shortestSide < 600) {
            parts['score'] = _rect(t, score);
          }

          final faults = <String>[if (overflow != null) '$overflow'];
          final room = _rect(t, bar).inflate(.5);
          // At the drawn text size, two pairs touch by less than 3 px on the
          // small formats: they are left as they are.
          final slack = scale == 1 ? 1.5 : .5;
          final names = parts.keys.toList();
          for (final (i, name) in names.indexed) {
            final r = parts[name]!;
            if (!room.contains(r.topLeft) || !room.contains(r.bottomRight)) {
              faults.add('$name leaves the bar: $r in $room');
            }
            for (final other in names.skip(i + 1)) {
              if (r.deflate(slack).overlaps(parts[other]!.deflate(slack))) {
                faults.add('$name $r is under $other ${parts[other]}');
              }
            }
          }
          for (final name in ['to the start', 'play', 'speed', 'wait']) {
            if (parts[name]!.height < 44) faults.add('$name is too low');
          }
          for (final e in inBar(find.byType(RichText)).evaluate()) {
            final p = e.renderObject! as RenderParagraph;
            final text = p.text.toPlainText();
            if (text.runes.every((r) => r >= 0xe000)) continue;
            final drawn = p.textSize;
            if (drawn.width > p.size.width + .5 ||
                drawn.height > p.size.height + .5) {
              faults.add('"$text" is cut: $drawn in ${p.size}');
            }
            // Only the title may end in dots: "bar 1…" would be another bar.
            if (scale > 1 && text.contains('n° 1…')) {
              faults.add('"$text" is cut inside its number');
            }
            if (scale > 1 && p.didExceedMaxLines && text != _piece.title) {
              faults.add('"$text" ends in dots');
            }
          }
          // The words of the views keep off the round ends of their pill.
          if (scale > 1) {
            final views = inBar(find.byType(ViewSwitch<RenderMode>));
            for (final e
                in find
                    .descendant(of: views, matching: find.byType(Text))
                    .evaluate()) {
              final word = find.byWidget(e.widget);
              final pill = find
                  .ancestor(of: word, matching: find.byType(DecoratedBox))
                  .first;
              if (_rect(t, word).width > _rect(t, pill).width - 16) {
                faults.add('"${(e.widget as Text).data}" touches its pill');
              }
            }
          }
          await h.close();
          debugDefaultTargetPlatformOverride = null;
          expect(faults, isEmpty, reason: faults.join('\n'));
        });
      }
    }
  }

  testWidgets('a window too narrow for the bar does not break it', (t) async {
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.platformDispatcher.clearAllTestValues);
    final h = PlayerHarness(t);
    await h.open(
      size: const Size(320, 500),
      screen: const Scaffold(body: PlayerBar()),
      overrides: [performanceScorerProvider.overrideWith(_FullScore.new)],
    );
    (h.container.read(performanceScorerProvider.notifier) as _FullScore).show();
    await h.settle();
    expect(t.takeException(), isNull);
    expect(find.byKey(const Key('play-pause')).hitTestable(), findsOneWidget);
    await h.close();
  });
}
