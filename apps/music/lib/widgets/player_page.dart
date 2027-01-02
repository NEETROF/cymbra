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

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../components/notation_sheet.dart';
import '../components/opening_bar.dart';
import '../l10n/gen/app_localizations.dart';
import '../layout/device_class.dart';
import '../painters/notation_palette.dart';
import '../painters/partition_painter.dart';
import '../painters/staff_hit_index.dart';
import '../src/rust/api/musicxml.dart' show System;
import '../state/measure_sounds.dart';
import '../state/notation_notifier.dart';
import '../state/player_data.dart';
import '../state/player_notifier.dart';
import '../state/player_preferences.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'drum_staff_names.dart';
import 'notation_help_area.dart';

final _palettes = <(NotationTheme, CymbraTokens, TextStyle), NotationPalette>{};

/// The colours of the notation on its sheet, the same object from one frame to
/// the next.
NotationPalette notationPaletteOf(BuildContext context, NotationTheme theme) {
  final tokens = context.tokens;
  final words = context.type.text(TextSize.s16, weight: FontWeight.w700);
  return _palettes[(theme, tokens, words)] ??= NotationPalette.drawn(
    theme,
    tokens,
    words: words,
  );
}

/// Under the sheet.
const double _bottomMargin = 18;

/// Lines wanted on the page: three for two staves, four for a lone one.
const int _grandLines = 3;
const int _loneLines = 4;

/// Staff space of the page in a sheet [height] high, for lines
/// [strideInSpaces] apart. The drawn page shows three lines (four when they
/// have one staff); [scale] is the size chosen by the player. At least two
/// lines always fit: the one being played and the next.
@visibleForTesting
double pageStaffSpace({
  required double height,
  required double strideInSpaces,
  required bool twoStaves,
  required double scale,
}) {
  final drawn =
      (height / ((twoStaves ? _grandLines : _loneLines) * strideInSpaces))
          .clamp(8.5, twoStaves ? 11.2 : 14.0);
  return math.min(drawn * scale, height / (2 * strideInSpaces));
}

final _pairs = Expando<List<System>>();

/// The lines of a drum page, as drawn: two measures each. When one of the
/// measures is dense enough to fill a line, the lines stay as they were laid
/// out.
@visibleForTesting
List<System> pairedSystems(List<System> systems) => _pairs[systems] ??= () {
  final measures = [for (final s in systems) ...s.measures];
  final dense = systems
      .take(math.max(0, systems.length - 1))
      .any((s) => s.measures.length < 2);
  if (dense) return systems;
  return [
    for (var i = 0; i < measures.length; i += 2)
      System(
        measures: Uint32List.fromList(measures.skip(i).take(2).toList()),
        staves: systems.first.staves,
      ),
  ];
}();

/// The whole page of the player: the engraved score, no keyboard. While the
/// piece plays, lines never move: a line already played is replaced by the next
/// one to come. Paused, the score can be scrolled through, and touching two
/// measures chooses a passage.
///
/// Drawings: `Refonte-lecteur-partition-*`, `Refonte-lecteur-page-suivante-*`.
class PlayerPage extends ConsumerStatefulWidget {
  const PlayerPage({super.key});

  @override
  ConsumerState<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends ConsumerState<PlayerPage> {
  final ScrollController _scroll = ScrollController();

  /// Per-measure hit rectangles, refilled by the painter on every frame.
  final List<MeasureHit> _hits = [];

  /// The first measure of an in-progress choice: the next touch closes it.
  int? _pendingStart;

  /// Whether the player is reading through the paused score by hand.
  bool _reading = false;

  /// The system last played, where the page stays when nothing plays.
  int _current = 0;

  /// The line that heads the page (see [pageOf]).
  int _origin = 0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScoreTap(TapUpDetails details) {
    final measure = measureAtPosition(_hits, details.localPosition);
    if (measure == null) return;
    final start = _pendingStart;
    setState(() => _pendingStart = start == null ? measure : null);
    if (start == null) return;
    ref.read(playerProvider.notifier).setPracticeRange(start, measure);
  }

  /// Keeps the hidden scroll position under the page, so that a drag starts
  /// from the lines in view.
  void _keepScrollAt(double offset) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _reading || !_scroll.hasClients) return;
      final to = offset.clamp(0.0, _scroll.position.maxScrollExtent);
      if ((_scroll.offset - to).abs() > 0.5) _scroll.jumpTo(to);
    });
  }

  bool _onUserScroll(UserScrollNotification notification) {
    if (notification.direction != ScrollDirection.idle && !_reading) {
      setState(() => _reading = true);
    }
    return false;
  }

  /// The line being played, or the last one that was.
  int _currentLine(PlayerData data, List<System> systems) {
    final slot = data.measureAt(data.referenceMs)?.index;
    if (slot != null) {
      final played = data.writtenMeasureAt(slot);
      final line = systems.indexWhere((s) => s.measures.contains(played));
      if (line >= 0) _current = line;
    }
    return math.min(_current, math.max(0, systems.length - 1));
  }

  /// The passage to repeat, or the first measure of the one being chosen.
  ({int start, int end})? _chosenRange(PlayerData data) {
    final pending = _pendingStart;
    if (pending != null) return (start: pending, end: pending);
    return switch ((data.practiceStartMeasure, data.practiceEndMeasure)) {
      (final start?, final end?) => (start: start, end: end),
      _ => null,
    };
  }

  /// Lays the lines out for [width], once this page is built.
  void _layOutFor(double width, ModalRoute<Object?>? route) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Under the choice of a passage: it lays the lines out for itself.
      final covered = switch (route?.secondaryAnimation?.status) {
        AnimationStatus.forward || AnimationStatus.completed => true,
        _ => false,
      };
      if (!mounted || covered) return;
      ref.read(notationProvider.notifier).setAvailableWidth(width);
    });
  }

  /// The lines of the page from [viewTop] down, or null when the score is shown
  /// as it is: read by hand, or whole on the sheet.
  List<PageLine>? _linesAt(
    double viewTop, {
    required int current,
    required int rows,
    required int count,
    required double rowHeight,
  }) {
    if (_reading || (count <= rows && _origin == 0)) return null;
    final lines = pageOf(
      current: current,
      rows: rows,
      count: count,
      origin: _origin,
    );
    return [
      for (final (i, line) in lines.indexed)
        (
          system: line.system,
          top: viewTop + i * rowHeight,
          height: rowHeight,
          coming: line.coming,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Built again when a page above it goes away.
    final route = ModalRoute.of(context);
    final notation = ref.watch(notationProvider);
    final data = ref.watch(playerProvider);
    final theme = ref.watch(
      playerPreferencesProvider.select((p) => p.notationTheme),
    );
    final scale = resolveScoreSize(
      ref.watch(playerPreferencesProvider.select((p) => p.scoreSize)),
      isPhone: context.isPhoneLayout,
    ).factor;
    final palette = notationPaletteOf(context, theme);
    if (data.isPlaying) _reading = false;
    final drums = drumStaffOf(l10n, data);
    final systems = data.isPercussion
        ? pairedSystems(notation.systems)
        : notation.systems;

    final Widget content;
    // The piece was loaded before this screen opened (see `PieceScreen`).
    if (!notation.hasDocument) {
      content = const SizedBox.shrink();
    } else {
      content = LayoutBuilder(
        builder: (context, constraints) {
          const margin = 24.0;
          final width = constraints.maxWidth - 2 * margin;
          final height = constraints.maxHeight;
          // The last line keeps clear of the edge of the sheet.
          final linesHeight = height - Gaps.lg;
          PartitionPainter painterAt(
            double staffSpace, {
            double viewTop = 0,
            List<PageLine>? page,
            StaffHitIndex? hitIndex,
            ({int start, int end})? range,
          }) => PartitionPainter(
            document: notation.document!,
            systems: systems,
            drums: drums,
            elapsedMs: data.referenceMs,
            measureStartMs: data.measureStartMs,
            writtenMeasureOf: data.writtenMeasureOf,
            songEndMs: data.songEndMs,
            tempo: data.tempo,
            activeNotes: data.activeNotes,
            selectedHands: data.selectedHands,
            mutedDrumPieces: data.mutedDrumPieces,
            viewTop: viewTop,
            viewBottom: viewTop + height,
            staffSpace: staffSpace,
            palette: palette,
            hitIndex: hitIndex,
            practiceRange: range,
            hitRects: _hits,
            page: page,
            nextLabel: l10n.playerNextLines,
          );

          final unit = painterAt(1);
          final space = pageStaffSpace(
            height: linesHeight,
            strideInSpaces: unit.systemStride,
            twoStaves: unit.hasTwoStaves,
            scale: scale,
          );
          // Lines are laid out for the reference staff space; painting them at
          // another one makes glyphs and spacing grow together.
          _layOutFor(width * 12 / space, route);

          final measurer = painterAt(space);
          final rows = math.max(
            1,
            (linesHeight / measurer.systemStride + 1e-6).floor(),
          );
          final count = systems.length;
          final current = _currentLine(data, systems);
          final rowHeight = linesHeight / rows;
          if (data.armed) {
            // The line to play is never under the bar that says how to start,
            // and it stays where it is once the piece plays.
            final row = count <= rows ? current : current % rows;
            final free = height - OpeningBar.reachOf(context) + _bottomMargin;
            _origin = (row + 1) * rowHeight > free ? current : 0;
          }
          _keepScrollAt(
            measurer.systemTopY(current) -
                (current - _origin) % rows * rowHeight,
          );

          final range = _chosenRange(data);
          return NotificationListener<UserScrollNotification>(
            onNotification: _onUserScroll,
            child: SingleChildScrollView(
              controller: _scroll,
              physics: data.isPlaying
                  ? const NeverScrollableScrollPhysics()
                  : null,
              padding: const EdgeInsets.symmetric(horizontal: margin),
              // Painted again as it scrolls: only the lines in view are drawn.
              child: ListenableBuilder(
                listenable: _scroll,
                builder: (context, _) {
                  final viewTop =
                      _scroll.hasClients && _scroll.position.hasPixels
                      ? _scroll.position.pixels
                      : 0.0;
                  final page = _linesAt(
                    viewTop,
                    current: current,
                    rows: rows,
                    count: count,
                    rowHeight: rowHeight,
                  );
                  return NotationHelpArea(
                    onExplain: () =>
                        ref.read(playerProvider.notifier).setPlaying(false),
                    drumLanes: data.isPercussion
                        ? data.presentedDrumLanes
                        : null,
                    measureOf: (sign, _) {
                      final written = measureNearest(_hits, sign.region.center);
                      return written == null
                          ? null
                          : soundingWrittenMeasure(data, written);
                    },
                    builder: (context, hitIndex) => GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      // Where it is touched matters: nothing to read aloud.
                      excludeFromSemantics: true,
                      onTapUp: _onScoreTap,
                      child: CustomPaint(
                        key: const Key('partition-canvas'),
                        painter: painterAt(
                          space,
                          viewTop: viewTop,
                          page: page,
                          hitIndex: hitIndex,
                          range: range,
                        ),
                        size: Size(
                          width,
                          math.max(height, measurer.heightFor(width)),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          );
        },
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, _bottomMargin),
      child: NotationSheet(
        dark: theme == NotationTheme.dark,
        child: Stack(
          children: [
            Positioned.fill(child: content),
            // Only while a first measure waits for the second one.
            if (_pendingStart != null)
              Positioned(
                left: Gaps.xl,
                bottom: data.armed ? OpeningBar.reachOf(context) : Gaps.lg,
                child: Text(
                  l10n.practiceToBar,
                  key: const Key('partition-tap-hint'),
                  style: context.type.text(
                    TextSize.s15,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
