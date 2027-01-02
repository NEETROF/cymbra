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
import 'package:music/src/rust/api/musicxml.dart';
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
  'narrow window': (Size(640, 800), TargetPlatform.macOS, 0.0),
  'landscape mini tablet': (Size(1133, 744), TargetPlatform.iOS, 0.0),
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

/// 128 measures for the drums.
ScoreDocument _longGroove() {
  final groove = sampleOpenGrooveDocument();
  final straight = groove.measures.last;
  return ScoreDocument(
    tempoMap: groove.tempoMap,
    mainTempo: groove.mainTempo,
    instruments: groove.instruments,
    playOrder: groove.playOrder,
    meta: groove.meta,
    staves: groove.staves,
    attributes: groove.attributes,
    measures: [
      groove.measures.first,
      for (var i = 1; i < 128; i++)
        NotationMeasure(
          repeats: noRepeats,
          index: i,
          clefs: straight.clefs,
          keyFifths: straight.keyFifths,
          time: straight.time,
          minWidth: straight.minWidth,
          columns: straight.columns,
          directions: straight.directions,
          notes: straight.notes,
        ),
    ],
  );
}

/// Opens the player on [format], far in a piece, with a full score.
Future<PlayerHarness> _open(
  WidgetTester t,
  (Size, TargetPlatform, double) format, {
  bool drums = false,
  double scale = 1,
  String language = 'fr',
  RenderMode mode = RenderMode.staff,
}) async {
  final (size, platform, side) = format;
  debugDefaultTargetPlatformOverride = platform;
  t.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(t.platformDispatcher.clearAllTestValues);
  t.view.padding = FakeViewPadding(left: side, right: side);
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
    port: drums ? 'TD-17' : 'Piano',
    locale: Locale(language),
    document: drums ? _longGroove() : sampleManyMeasureDocument(bars: 128),
    piece: _piece,
    overrides: [
      performanceScorerProvider.overrideWith(_FullScore.new),
      catalogServiceProvider.overrideWithValue(catalog),
      connectivityServiceProvider.overrideWithValue(MockConnectivityService()),
    ],
  );
  h.player.setMode(mode);
  // Far in the piece, where the measures have three figures.
  h.player.state = h.data.copyWith(
    armed: false,
    blocked: true,
    elapsedMs: 0.0 + h.data.measureStartMs.last + h.data.outputOffsetMs,
  );
  (h.container.read(performanceScorerProvider.notifier) as _FullScore).show();
  await h.settle();
  // Past the leap of the figure at a new level.
  await h.settle();
  return h;
}

void main() {
  for (final MapEntry(key: format, value: (size, platform, side))
      in _formats.entries) {
    for (final drums in [false, true]) {
      for (final (language, scale) in [
        for (final language in ['fr', 'en'])
          for (final scale in [1.0, 1.3, 2.0]) (language, scale),
      ]) {
        testWidgets('$format, ${drums ? 'drums' : 'piano'}, text x$scale, '
            '$language', (t) async {
          final h = await _open(
            t,
            (size, platform, side),
            drums: drums,
            scale: scale,
            language: language,
          );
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
          // The drum staff of a large screen carries the score itself, except
          // on a narrow one.
          if (!drums || size.shortestSide < 600 || size.width < 900) {
            parts['score'] = _rect(t, score);
          }

          final faults = <String>[if (overflow != null) '$overflow'];
          final room = _rect(t, bar).inflate(.5);
          final names = parts.keys.toList();
          for (final (i, name) in names.indexed) {
            final r = parts[name]!;
            if (!room.contains(r.topLeft) || !room.contains(r.bottomRight)) {
              faults.add('$name leaves the bar: $r in $room');
            }
            for (final other in names.skip(i + 1)) {
              if (r.deflate(.5).overlaps(parts[other]!.deflate(.5))) {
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
            if (text.contains('n° 1…')) {
              faults.add('"$text" is cut inside its number');
            }
            if (p.didExceedMaxLines) {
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

  // The drawings place them there: only the other formats give way.
  for (final (format, drums, left) in [
    ('phone', false, 250.0),
    ('phone', true, 240.0),
    ('tablet', false, 496.0),
    ('tablet', true, 468.0),
    ('computer', false, 528.0),
    ('computer', true, 500.0),
  ]) {
    testWidgets('the buttons stand where drawn: $format, '
        '${drums ? 'drums' : 'piano'}', (t) async {
      final h = await _open(t, _formats[format]!, drums: drums);
      expect(t.getTopLeft(find.byKey(const Key('back-to-start'))).dx, left);
      await h.close();
      debugDefaultTargetPlatformOverride = null;
    });
  }

  for (final (width, words) in [
    (1024.0, false),
    (1099.0, false),
    (1100.0, true),
    (1133.0, true),
  ]) {
    testWidgets('a bar $width wide shows ${words ? 'words' : 'icons'}', (
      t,
    ) async {
      final h = await _open(t, (Size(width, 744), TargetPlatform.iOS, 0));
      final shown = words ? findsOneWidget : findsNothing;
      expect(find.text('M\u2019attendre'), shown);
      expect(find.text('Partition'), shown);
      await h.close();
      debugDefaultTargetPlatformOverride = null;
    });
  }

  testWidgets('without room for the measure it is written in figures, and said '
      'whole', (t) async {
    final semantics = t.ensureSemantics();
    final h = await _open(t, _formats['small phone']!, drums: true);
    expect(find.text('128 / 128'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Mesure 128 sur 128')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('128 / 128')), findsNothing);
    semantics.dispose();
    await h.close();
    debugDefaultTargetPlatformOverride = null;
  });

  for (final drums in [false, true]) {
    for (final mode in [RenderMode.staff, RenderMode.partition]) {
      testWidgets('an upright tablet has its bar on two lines, '
          '${drums ? 'drums' : 'piano'}, ${mode.name}', (t) async {
        final h = await _open(
          t,
          _formats['upright tablet']!,
          drums: drums,
          mode: mode,
        );
        expect(t.getSize(find.byType(PlayerBar)).height, 116);
        // The whole title, its composer and the measure, above the buttons.
        final title = t.renderObject<RenderParagraph>(
          find.descendant(
            of: find.text(_piece.title),
            matching: find.byType(RichText),
          ),
        );
        expect(title.didExceedMaxLines, isFalse);
        expect(
          find.text('Jean-Sébastien Bach · mesure 128 sur 128'),
          findsOneWidget,
        );
        expect(find.text('M\u2019attendre'), findsOneWidget);
        expect(
          _rect(t, find.byType(PieceHeading)).bottom,
          lessThanOrEqualTo(_rect(t, find.byKey(const Key('play-pause'))).top),
        );
        await h.close();
        debugDefaultTargetPlatformOverride = null;
      });
    }
  }

  for (final mode in [
    RenderMode.synthesia,
    RenderMode.stage,
    RenderMode.staff,
  ]) {
    testWidgets('an upright tablet shows the score of the drums in the bar '
        'alone, ${mode.name}', (t) async {
      final h = await _open(
        t,
        _formats['upright tablet']!,
        drums: true,
        mode: mode,
      );
      expect(find.byType(LiveScore), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(PlayerBar),
          matching: find.byType(LiveScore),
        ),
        findsOneWidget,
      );
      // The legend stays in view, clear of the first two columns.
      if (mode == RenderMode.synthesia) {
        final legend = _rect(t, find.byType(ColorLegend));
        expect(legend.left, greaterThan(744 * .43));
        expect(legend.right, lessThan(744 * .75));
        // The strokes of the foot do not run through its words.
        expect(
          t.widget<ColorLegend>(find.byType(ColorLegend)).backing,
          isNotNull,
        );
      }
      await h.close();
      debugDefaultTargetPlatformOverride = null;
    });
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
