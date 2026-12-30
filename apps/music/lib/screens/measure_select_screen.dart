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

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../components/buttons.dart';
import '../components/chips.dart';
import '../components/player_controls.dart';
import '../components/notation_sheet.dart';
import '../l10n/gen/app_localizations.dart';
import '../layout/device_class.dart';
import '../painters/partition_painter.dart';
import '../state/measure_notes.dart';
import '../state/notation_notifier.dart';
import '../state/player_data.dart';
import '../state/player_notifier.dart';
import '../state/player_preferences.dart';
import '../state/practice_settings_store.dart';
import '../state/score_catalog.dart';
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_type.dart';
import '../theme/redesign_theme.dart';
import '../widgets/player_page.dart';

/// Opens the dedicated measure-selection mode over the player (change:
/// add-in-game-measure-selection, D3): pauses playback — the only session
/// mutation before a choice is confirmed — then pushes the full-screen route.
/// A no-op when the piece has no engraved notation or no measure table (the
/// demo score), where there is nothing to pick on.
///
/// [draft] is the passage to start from, instead of the one last practised.
void openMeasureSelect(
  BuildContext context,
  WidgetRef ref, {
  (int, int)? draft,
}) {
  final document = ref.read(notationProvider).hasDocument;
  if (!canChoosePassage(ref.read(playerProvider), document: document)) return;
  // Paused first: leaving this screen never starts the piece by itself.
  final player = ref.read(playerProvider.notifier)
    ..setPlaying(false)
    ..pauseForSettings();
  unawaited(
    Navigator.of(context)
        .push(measureSelectRoute(draft: draft))
        .then((_) => player.leaveSettings(resume: false)),
  );
}

/// Whether the piece has measures to choose from. A lesson plays it whole.
bool canChoosePassage(PlayerData data, {required bool document}) =>
    document && data.measureStartMs.isNotEmpty && data.lessonContext == null;

/// "Bar 3", "Bars 3 and 4", "Bars 3 to 6".
String passageName(AppLocalizations l10n, ({int start, int end}) range) =>
    switch (range.end - range.start) {
      0 => l10n.measureSelectOne(range.start + 1),
      1 => l10n.measureSelectTwo(range.start + 1, range.end + 1),
      _ => l10n.measureSelectRange(range.start + 1, range.end + 1),
    };

/// The choice of a passage, for a piece already paused.
Route<void> measureSelectRoute({(int, int)? draft}) =>
    MaterialPageRoute<void>(builder: (_) => MeasureSelectScreen(draft: draft));

/// Chooses the passage to work on: the engraved score alone, scrolling, and
/// what will be played under it. Touching a measure starts a passage, touching
/// another closes it, and dragging a handle moves an end. Nothing changes in
/// the piece until the button is pressed; leaving forgets the choice. Pushed
/// over the player, which stays alive underneath.
///
/// Drawings: `Refonte-passage-*`.
class MeasureSelectScreen extends ConsumerStatefulWidget {
  const MeasureSelectScreen({super.key, this.draft});

  /// The passage drafted on arrival.
  final (int, int)? draft;

  @override
  ConsumerState<MeasureSelectScreen> createState() =>
      _MeasureSelectScreenState();
}

class _MeasureSelectScreenState extends ConsumerState<MeasureSelectScreen> {
  final ScrollController _scroll = ScrollController();

  /// Per-measure hit rectangles, refilled by the painter every frame, so a
  /// touch maps to the measure actually engraved under it.
  final List<MeasureHit> _hits = [];

  /// The drafted passage (0-based, both ends included).
  ({int start, int end})? _range;

  /// Whether the next touch closes the passage started by the last one.
  bool _closing = false;

  /// Whether the player chose something: the saved passage, read later, must
  /// not take its place.
  bool _touched = false;

  /// Whether the passage found on arrival was brought into view.
  bool _shown = false;

  /// Margin of the score in the sheet. It belongs to the touch area: a handle
  /// at the end of a line stands on its edge.
  static const _inset = Offset(Gaps.lg, 0);

  /// Which end is being dragged.
  bool _draggingStart = false;

  late double _speed = ref.read(playerProvider).speed;

  @override
  void initState() {
    super.initState();
    // The passage asked for, else the one being worked on, else the last one
    // worked on in this piece, else none.
    final data = ref.read(playerProvider);
    if (widget.draft case (final first, final last)) {
      _range = (start: first, end: last);
    } else if ((data.practiceStartMeasure, data.practiceEndMeasure) case (
      final start?,
      final end?,
    ) when data.isSelectiveRun) {
      _range = (start: start, end: end);
    } else {
      unawaited(_prefillFromSaved());
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _prefillFromSaved() async {
    final scoreKey = pieceIdentityOf(
      ref.read(selectedScoreProvider),
      ref.read(playerProvider).title,
    );
    final saved = await ref.read(practiceSettingsStoreProvider).load(scoreKey);
    if (!mounted || _touched) return;
    final applied = saved?.clampedTo(
      ref.read(playerProvider).practiceMeasureCount,
    );
    if (applied == null) return;
    setState(
      () => _range = (start: applied.startMeasure, end: applied.endMeasure),
    );
  }

  void _onTap(TapUpDetails details) {
    final measure = measureAtPosition(_hits, details.localPosition - _inset);
    if (measure == null) return;
    _touched = true;
    setState(() {
      final from = _range;
      if (_closing && from != null) {
        _range = (
          start: math.min(from.start, measure),
          end: math.max(from.end, measure),
        );
        _closing = false;
      } else {
        _range = (start: measure, end: measure);
        _closing = true;
      }
    });
  }

  /// The handle under [position], if any.
  bool? _handleAt(Offset position) {
    final range = _range;
    if (range == null) return null;
    final handles = handlesOf(_hits, range);
    double from(Offset? handle) => handle == null
        ? double.infinity
        : (handle + _inset - position).distance;
    final start = from(handles.start);
    final end = from(handles.end);
    if (math.min(start, end) > CymbraMetrics.touch / 2 + 4) return null;
    return start < end;
  }

  void _onDrag(DragUpdateDetails details) {
    final measure = measureNearest(_hits, details.localPosition - _inset);
    final range = _range;
    if (measure == null || range == null) return;
    _touched = true;
    _closing = false;
    final next = _draggingStart
        ? (start: math.min(measure, range.end), end: range.end)
        : (start: range.start, end: math.max(measure, range.start));
    if (next != range) setState(() => _range = next);
    _followFinger(details.localPosition.dy);
  }

  /// Scrolls when the finger comes near the top or the bottom of the sheet.
  void _followFinger(double y) {
    final position = _scroll.position;
    const edge = 48.0;
    final above = position.pixels + edge - y;
    final below = y - (position.pixels + position.viewportDimension - edge);
    final by = above > 0
        ? -above
        : below > 0
        ? below
        : 0.0;
    if (by == 0) return;
    _scroll.jumpTo(
      (position.pixels + by.clamp(-14, 14)).clamp(0, position.maxScrollExtent),
    );
  }

  /// Brings the passage found on arrival into view, once the lines are laid
  /// out. The page is then left to the player.
  void _showPassage(PartitionPainter page) {
    final range = _range;
    if (_shown || range == null) return;
    // The new lines come with the next build.
    if (!listEquals(ref.read(notationProvider).systems, page.systems)) return;
    _shown = true;
    final position = _scroll.position;
    if (_touched || position.pixels > 0) return;
    int lineOf(int measure) =>
        page.systems.indexWhere((s) => s.measures.contains(measure));
    final (first, last) = (lineOf(range.start), lineOf(range.end));
    if (first < 0 || last < 0) return;
    final bottom = page.systemTopY(last) + page.systemHeight;
    if (bottom <= position.viewportDimension) return;
    _scroll.jumpTo(math.min(page.systemTopY(first), position.maxScrollExtent));
  }

  void _confirm() {
    final range = _range;
    if (range == null) return;
    ref.read(playerProvider.notifier)
      ..setSpeed(_speed)
      ..setPracticeRange(range.start, range.end);
    Navigator.of(context).pop();
  }

  void _wholePiece() {
    ref.read(playerProvider.notifier)
      ..setSpeed(_speed)
      ..clearPracticeRange();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => RedesignTheme(
    child: Builder(
      builder: (context) {
        final compact = context.metrics.compact;
        return Scaffold(
          body: SafeArea(
            bottom: !compact,
            child: Column(
              children: [
                _Header(hasRange: _range != null),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: compact ? 0 : Gaps.xl,
                    ),
                    child: _sheet(context),
                  ),
                ),
                _Footer(
                  range: _range,
                  speed: _speed,
                  onSpeed: (speed) => setState(() => _speed = speed),
                  onConfirm: _range == null ? null : _confirm,
                  onWholePiece: _wholePiece,
                ),
              ],
            ),
          ),
        );
      },
    ),
  );

  Widget _sheet(BuildContext context) {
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
    final sheet = NotationSheet(
      dark: theme == NotationTheme.dark,
      // Guarded where this screen opens; the piece may still change under it.
      child: !notation.hasDocument || data.measureStartMs.isEmpty
          ? const SizedBox.expand()
          : LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth - 2 * _inset.dx;
                final space = 12.0 * scale;
                PartitionPainter painter([double top = 0]) => PartitionPainter(
                  document: notation.document!,
                  systems: notation.systems,
                  // Before the first measure: nothing is being played here.
                  elapsedMs: -1,
                  measureStartMs: data.measureStartMs,
                  songEndMs: data.songEndMs,
                  selectedHands: data.selectedHands,
                  mutedDrumPieces: data.mutedDrumPieces,
                  viewTop: top,
                  viewBottom: top + constraints.maxHeight,
                  staffSpace: space,
                  palette: palette,
                  practiceRange: _range,
                  handles: true,
                  hitRects: _hits,
                );
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  // Closing: the player lays the lines out again for itself.
                  if (!mounted || !(ModalRoute.isCurrentOf(context) ?? true)) {
                    return;
                  }
                  ref
                      .read(notationProvider.notifier)
                      .setAvailableWidth(width / scale);
                  _showPassage(painter());
                });
                final height = math.max(
                  constraints.maxHeight,
                  painter().heightFor(width),
                );
                return SingleChildScrollView(
                  controller: _scroll,
                  // Painted again as it scrolls: only the lines in view are
                  // drawn.
                  child: ListenableBuilder(
                    listenable: _scroll,
                    builder: (context, _) => RawGestureDetector(
                      behavior: HitTestBehavior.opaque,
                      gestures: {
                        _HandleDrag:
                            GestureRecognizerFactoryWithHandlers<_HandleDrag>(
                              _HandleDrag.new,
                              (drag) => drag
                                ..onHandle = _handleAt
                                ..onStart = ((_) =>
                                    _draggingStart = drag.grabbedStart)
                                ..onUpdate = _onDrag,
                            ),
                        TapGestureRecognizer:
                            GestureRecognizerFactoryWithHandlers<
                              TapGestureRecognizer
                            >(
                              TapGestureRecognizer.new,
                              (tap) => tap.onTapUp = _onTap,
                            ),
                      },
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: _inset.dx),
                        child: CustomPaint(
                          key: const Key('measure-select-canvas'),
                          painter: painter(
                            _scroll.hasClients && _scroll.position.hasPixels
                                ? _scroll.position.pixels
                                : 0,
                          ),
                          size: Size(width, height),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
    return sheet;
  }
}

/// Drags a handle at once, before the page can take the gesture to scroll, and
/// leaves every other touch to the page.
class _HandleDrag extends PanGestureRecognizer {
  /// Which handle is there: true for the first, false for the last.
  bool? Function(Offset position)? onHandle;
  bool grabbedStart = false;

  @override
  bool isPointerAllowed(PointerEvent event) {
    final start = onHandle?.call(event.localPosition);
    if (start == null) return false;
    grabbedStart = start;
    return super.isPointerAllowed(event);
  }

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.hasRange});

  final bool hasRange;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    return SizedBox(
      height: compact ? 54 : 72,
      child: Padding(
        padding: EdgeInsets.only(
          left: compact ? 0 : Gaps.md,
          right: compact ? Gaps.sm : 28,
        ),
        child: Row(
          children: [
            IconButton(
              icon: const Icon(Icons.arrow_back),
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            SizedBox(width: compact ? Gaps.xs : 10),
            Text(
              l10n.measureSelectTitle,
              key: const Key('measure-select-title'),
              style: context.type.title(
                compact ? TitleSize.s20 : TitleSize.s26,
                weight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: Gaps.lg),
            Expanded(
              child: Text(
                compact && hasRange
                    ? l10n.measureSelectHintShort
                    : l10n.measureSelectHint,
                textAlign: TextAlign.end,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.muted(
                  compact ? TextSize.s13 : TextSize.s15,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What will be played, how fast, and the button.
class _Footer extends ConsumerWidget {
  const _Footer({
    required this.range,
    required this.speed,
    required this.onSpeed,
    required this.onConfirm,
    required this.onWholePiece,
  });

  final ({int start, int end})? range;
  final double speed;
  final ValueChanged<double> onSpeed;
  final VoidCallback? onConfirm;
  final VoidCallback onWholePiece;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final data = ref.watch(playerProvider);
    final bpm = math.max(1, (data.currentBpm * speed).round());
    return SizedBox(
      height: compact ? 74 : 112,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: compact ? Gaps.xs : 28),
        child: Row(
          children: [
            Expanded(
              child: range == null
                  ? const SizedBox.shrink()
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          passageName(l10n, range!),
                          key: const Key('measure-select-range'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.type.title(
                            compact ? TitleSize.s18 : TitleSize.s24,
                            weight: FontWeight.w700,
                          ),
                        ),
                        if (!compact)
                          Text(
                            _notes(l10n, data, range!),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.type.muted(TextSize.s15),
                          ),
                      ],
                    ),
            ),
            SpeedStepper(
              key: const Key('measure-select-speed'),
              roomy: true,
              speedText: l10n.playSpeedPercent((speed * 100).round()),
              bpm: bpm,
              bpmLabel: l10n.playSpeedBeats(bpm),
              slowerLabel: l10n.playerSlower,
              fasterLabel: l10n.playerFaster,
              onSlower: speed > kMinSpeed ? () => onSpeed(speed - .25) : null,
              onFaster: speed < kMaxSpeed ? () => onSpeed(speed + .25) : null,
            ),
            SizedBox(width: compact ? Gaps.md : Gaps.lg),
            FilterPill(
              key: const Key('measure-select-whole'),
              label: l10n.measureSelectWholePiece,
              selected: false,
              onPressed: onWholePiece,
            ),
            SizedBox(width: compact ? Gaps.md : 20),
            ButtonScale(
              size: compact ? ButtonSize.medium : ButtonSize.large,
              child: FilledButton.icon(
                key: const Key('measure-select-confirm'),
                onPressed: onConfirm,
                icon: const Icon(Icons.repeat),
                label: Text(
                  compact
                      ? l10n.measureSelectConfirm
                      : l10n.measureSelectConfirmLong,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _notes(
    AppLocalizations l10n,
    PlayerData data,
    ({int start, int end}) range,
  ) {
    final counted = notesPerMeasure(data, notes: data.selectedNotes);
    final count = counted
        .skip(range.start)
        .take(range.end - range.start + 1)
        .fold(0, (a, b) => a + b);
    final from = [
      for (var slot = 0; slot < data.measureStartMs.length; slot++)
        if (data.writtenMeasureAt(slot) == range.start)
          data.measureStartMs[slot],
    ].firstOrNull;
    final tied = from == null ? 0 : data.notesTiedInto(from).length;
    final notes = l10n.measureSelectNotes(count + tied);
    return data.hasMultipleStaves
        ? l10n.measureSelectNotesHands(notes, data.selectedHands.name)
        : notes;
  }
}
