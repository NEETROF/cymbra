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

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../components/buttons.dart';
import '../components/cards.dart';
import '../components/measure_overview.dart';
import '../components/mistake_pictures.dart';
import '../components/panel.dart';
import '../components/piece_heading.dart';
import '../components/score_sheet.dart' show ListenButton;
import '../components/segmented_tabs.dart';
import '../components/text_height.dart';
import '../layout/device_class.dart';
import '../painters/excerpt_painter.dart';
import '../services/audio_service.dart';
import '../state/drum_kit.dart';
import '../state/performance_scoring_core.dart';
import '../state/player_data.dart';
import '../state/run_review.dart';
import '../state/session_summary.dart';
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import '../theme/redesign_theme.dart';
import 'kit_parts.dart';
import 'run_texts.dart';

/// Opens the review of a run, on the mistakes of [passage] first. Returns the
/// measures the player wants to practise, or null to go back to the summary.
Future<PracticePassage?> showMistakeReplay(
  BuildContext context,
  RunReview review, {
  PracticePassage? passage,
  bool canPractise = true,
}) => Navigator.of(context).push(
  MaterialPageRoute<PracticePassage>(
    builder: (_) => RedesignTheme(
      child: MistakeReviewPage(
        review: review,
        passage: passage,
        canPractise: canPractise,
      ),
    ),
  ),
);

/// What the review plays.
enum _Source { mine, score }

/// One mistake at a time: where it is, what happened, and how it sounded.
///
/// Drawings: `Refonte-revoir-*`, `Refonte-batterie-revoir-*`,
/// `Refonte-partitions-debout-*`.
class MistakeReviewPage extends ConsumerStatefulWidget {
  const MistakeReviewPage({
    super.key,
    required this.review,
    this.passage,
    this.canPractise = true,
  });

  final RunReview review;
  final PracticePassage? passage;

  /// Whether the measures can be practised alone: a lesson plays the whole piece.
  final bool canPractise;

  @override
  ConsumerState<MistakeReviewPage> createState() => _MistakeReviewPageState();
}

class _MistakeReviewPageState extends ConsumerState<MistakeReviewPage>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;
  final Set<int> _sounding = {};

  /// Captured, so that [dispose] never touches `ref`.
  late final AudioService _audio;

  RunReview get _review => widget.review;
  ReplayScore get _score => _review.score;
  List<RunMistake> get _mistakes => _review.mistakes;

  /// What the player played, rebuilt from the judgments: a missed note is
  /// silent, a wrong one is heard.
  late final List<TimedNote> _played = playedNotesOf(_score, _review.result);

  _Source _source = _Source.mine;
  bool _playing = false;
  int _index = 0;
  double _elapsed = 0;

  /// On a mistake rather than somewhere in the piece: listening starts with its
  /// measure.
  bool _onStep = false;

  /// The played measures on the paper.
  late List<int> _slots;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    _audio = ref.read(audioServiceProvider);
    _slots = _review.slotsFor(widget.passage);
    if (_mistakes.isEmpty) return;
    final first = _mistakes.indexWhere((m) => _slots.contains(m.slot));
    _goTo(math.max(0, first));
  }

  @override
  void dispose() {
    _ticker.dispose();
    _audio.allNotesOff();
    super.dispose();
  }

  // --- Moving ---------------------------------------------------------------

  void _goTo(int index) {
    _index = index;
    _elapsed = _mistakes[index].startMs.toDouble();
    _onStep = true;
    _show(_mistakes[index].slot);
  }

  /// The mistake to describe when the piece is at [ms]: the last one heard by
  /// then, or the first one to come.
  int _lastMistakeAt(double ms) =>
      math.max(0, _mistakes.lastIndexWhere((m) => m.startMs <= ms));

  /// Turns the page only when [slot] is not on it.
  void _show(int slot) {
    if (_slots.contains(slot)) return;
    final passage = _review.slotsFor(widget.passage);
    if (passage.contains(slot)) {
      _slots = passage;
      return;
    }
    _slots = [
      if (slot + 1 >= _score.slotCount && slot > 0) slot - 1,
      slot,
      if (slot + 1 < _score.slotCount) slot + 1,
    ];
  }

  void _step(int by) {
    _pause();
    setState(() => _goTo(_index + by));
  }

  void _toMeasure(int measure) {
    _pause();
    final index = _mistakes.indexWhere((m) => m.measure == measure);
    setState(() {
      if (index >= 0) return _goTo(index);
      for (var slot = 0; slot < _score.slotCount; slot++) {
        if (_score.measureOfSlot(slot) != measure) continue;
        _elapsed = _score.slotStart(slot);
        _index = _lastMistakeAt(_elapsed);
        _onStep = false;
        return _show(slot);
      }
    });
  }

  // --- Listening ------------------------------------------------------------

  void _onTick(Duration elapsed) {
    final dt = (elapsed - _lastTick).inMicroseconds / 1000.0;
    _lastTick = elapsed;
    if (!_playing || dt <= 0 || dt > 100) return;
    final next = _elapsed + dt;
    _sound(_elapsed, next);
    if (next >= _score.songEndMs) {
      _pause();
      setState(() => _elapsed = _score.songEndMs);
      return;
    }
    setState(() {
      _elapsed = next;
      _show(_score.slotOf(next));
      // Listening starts with the measure, a little before the mistake that is
      // described: never back to an earlier one.
      _index = math.max(_index, _lastMistakeAt(next));
    });
  }

  /// A kit goes through the drum channel, never the melodic one: a snare number
  /// sent to the piano comes out as a piano note.
  void _sound(double from, double to) {
    final edges = scoreNoteEdges(
      visible: _source == _Source.mine ? _played : _score.notes,
      from: from,
      to: to,
      sounding: _sounding,
    );
    for (final pitch in edges.stops) {
      _score.isPercussion ? _audio.drumOff(pitch) : _audio.noteOff(pitch);
      _sounding.remove(pitch);
    }
    for (final pitch in edges.starts) {
      _score.isPercussion ? _audio.drumOn(pitch) : _audio.noteOn(pitch);
      _sounding.add(pitch);
    }
  }

  void _pause() {
    _audio.allNotesOff();
    _sounding.clear();
    if (!_playing) return;
    _ticker.stop();
    setState(() => _playing = false);
  }

  void _togglePlay() {
    if (_playing) return _pause();
    if (_onStep) {
      _elapsed = _score.slotStart(_score.slotOf(_elapsed));
    } else if (_elapsed >= _score.songEndMs) {
      _elapsed = 0;
      _index = 0;
    }
    _lastTick = Duration.zero;
    setState(() {
      _playing = true;
      _onStep = false;
      _show(_score.slotOf(_elapsed));
    });
    _ticker.start();
  }

  void _listenTo(_Source source) {
    _audio.allNotesOff();
    _sounding.clear();
    setState(() => _source = source);
  }

  // --- Drawing --------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final gap = SizedBox(height: compact ? 8 : 16);
    return Material(
      color: context.tokens.background,
      child: SafeArea(
        bottom: false,
        minimum: EdgeInsets.symmetric(horizontal: compact ? 16 : 0),
        child: LayoutBuilder(
          builder: (context, box) {
            final side = compact ? 8.0 : (box.maxWidth >= 1400 ? 40.0 : 36.0);
            final roomy = box.maxHeight > 940;
            if (context.isUpright) return _upright(context, box, side);
            return Padding(
              padding: EdgeInsets.fromLTRB(
                side,
                0,
                side,
                compact ? 8 : (roomy ? 32 : 16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: compact ? 54 : (roomy ? 80 : 76),
                    ),
                    child: _header(context, box.maxWidth),
                  ),
                  if (!compact) const SizedBox(height: 16),
                  Expanded(child: _paper()),
                  gap,
                  SizedBox(
                    height: heightForText(
                      context,
                      compact ? 84 : (roomy ? 160 : 150),
                    ),
                    child: _panel(context),
                  ),
                  gap,
                  _measures(context, roomy),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// The paper, the mistake and the piece one under the other. They scroll in a
  /// window too low for the three.
  Widget _upright(BuildContext context, BoxConstraints box, double side) =>
      SingleChildScrollView(
        child: SizedBox(
          height: math.max(box.maxHeight, heightForText(context, 860)),
          child: Padding(
            padding: EdgeInsets.fromLTRB(side, 0, side, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: 76, child: _header(context, box.maxWidth)),
                const SizedBox(height: 20),
                Flexible(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 336),
                    child: _paper(),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: heightForText(context, 312),
                  child: _panel(context),
                ),
                const SizedBox(height: 20),
                _measures(context, true),
              ],
            ),
          ),
        ),
      );

  Widget _header(BuildContext context, double width) {
    final texts = RunTexts(context);
    final l10n = texts.l10n;
    final compact = context.metrics.compact;
    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              Transform.translate(
                offset: Offset(compact ? -12 : -6, 0),
                child: IconButton(
                  tooltip: l10n.reviewBack,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.arrow_back),
                ),
              ),
              Expanded(
                child: PieceHeading(
                  title: _review.result.title,
                  detail: compact
                      ? l10n.reviewTitle
                      : '${l10n.reviewTitle} · '
                            '${texts.percent(_review.result.overallSyncPct)}',
                ),
              ),
            ],
          ),
        ),
        ListenButton(
          key: const Key('review-play'),
          playing: _playing,
          tooltip: _playing ? l10n.reviewPause : l10n.reviewPlay,
          onPressed: _togglePlay,
        ),
        // The drawn button stands a little left of the middle on a phone.
        SizedBox(width: compact && width > 760 ? 40 : Gaps.sm),
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: SizedBox(
              width: heightForText(
                context,
                compact ? 234 : (context.isUpright ? 270 : 290),
              ),
              child: SegmentedTabs(
                values: _Source.values,
                selected: _source,
                expand: true,
                labelOf: (source) => switch (source) {
                  _Source.mine => l10n.reviewMine,
                  _Source.score => l10n.reviewScore,
                },
                onSelected: _listenTo,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _paper() => PaperSurface(
    child: Builder(
      builder: (context) {
        final compact = context.metrics.compact;
        final texts = RunTexts(context);
        return Padding(
          padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 14),
          child: Semantics(
            image: true,
            label: texts.measures(
              PracticePassage(
                _score.measureOfSlot(_slots.first),
                _score.measureOfSlot(_slots.last),
              ),
            ),
            child: CustomPaint(
              size: Size.infinite,
              painter: ExcerptPainter(
                score: _score,
                slots: _slots,
                tokens: context.tokens,
                marks: _review.marks,
                ringed: _mistakes.isEmpty
                    ? const {}
                    : {for (final j in _mistakes[_index].expected) j.noteIndex},
                columnMs: _mistakes.isEmpty && !_playing ? null : _elapsed,
                ringWidth: compact ? 2.4 : 3.4,
              ),
            ),
          ),
        );
      },
    ),
  );

  Widget _panel(BuildContext context) {
    final texts = RunTexts(context);
    final l10n = texts.l10n;
    final compact = context.metrics.compact;
    if (_mistakes.isEmpty) return _noMistake(context, texts);
    final mistake = _mistakes[_index];
    final chosen = widget.passage ?? _review.passage;
    final passage = chosen != null && chosen.contains(mistake.measure)
        ? chosen
        : PracticePassage(mistake.measure, mistake.measure);
    final steps = [
      StepButton(
        icon: Icons.arrow_back,
        tooltip: l10n.reviewPrevious,
        onPressed: _index == 0 ? null : () => _step(-1),
      ),
      SizedBox(width: compact ? 6 : 10),
      StepButton(
        icon: Icons.arrow_forward,
        tooltip: l10n.reviewNext,
        onPressed: _index + 1 == _mistakes.length ? null : () => _step(1),
      ),
    ];
    final practise = ButtonScale(
      size: compact ? ButtonSize.small : ButtonSize.large,
      child: compact
          ? WideButton(
              width: 158,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(passage),
                child: Text(texts.practise(passage)),
              ),
            )
          : WideButton(
              width: 230,
              child: FilledButton.icon(
                onPressed: () => Navigator.of(context).pop(passage),
                icon: const Icon(Icons.repeat_rounded),
                label: Text(texts.practise(passage)),
              ),
            ),
    );
    if (context.isUpright) {
      return Panel(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 26),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _words(context, texts, mistake)),
                const SizedBox(width: Gaps.md),
                ...steps,
              ],
            ),
            const SizedBox(height: Gaps.lg),
            Expanded(
              child: Row(
                spacing: 20,
                children: [
                  Expanded(child: _picture(texts, mistake)),
                  if (widget.canPractise) practise,
                ],
              ),
            ),
          ],
        ),
      );
    }
    return Panel(
      padding: EdgeInsets.only(
        left: compact ? 8 : 20,
        right: compact ? 10 : 24,
      ),
      child: LayoutBuilder(
        builder: (context, box) => Row(
          children: [
            ...steps,
            SizedBox(width: compact ? 10 : 26),
            Expanded(flex: 12, child: _words(context, texts, mistake)),
            if (box.maxWidth > 620) ...[
              const SizedBox(width: Gaps.md),
              Expanded(flex: 14, child: _picture(texts, mistake)),
              SizedBox(width: compact ? 20 : 40),
            ] else
              const SizedBox(width: Gaps.sm),
            if (widget.canPractise) practise,
          ],
        ),
      ),
    );
  }

  Widget _noMistake(BuildContext context, RunTexts texts) {
    final l10n = texts.l10n;
    final compact = context.metrics.compact;
    return Panel(
      padding: EdgeInsets.symmetric(horizontal: compact ? 16 : 28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.summaryNoMistake,
            style: context.type.title(
              compact ? TitleSize.s19 : TitleSize.s32,
              color: context.tokens.success,
            ),
          ),
          Text(
            l10n.summaryAllRight(_review.noteCount),
            style: context.type.text(compact ? TextSize.s13 : TextSize.s17),
          ),
        ],
      ),
    );
  }

  /// Which mistake it is, what was played, and where.
  Widget _words(BuildContext context, RunTexts texts, RunMistake mistake) {
    final l10n = texts.l10n;
    final type = context.type;
    final compact = context.metrics.compact;
    return Semantics(
      liveRegion: !_playing,
      container: true,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.reviewCount(
              mistake.isSlow ? 'slow' : 'mistake',
              _index + 1,
              _mistakes.length,
            ),
            maxLines: 1,
            style: type.muted(
              compact ? TextSize.s12 : TextSize.s15,
              weight: FontWeight.w600,
            ),
          ),
          // A chord is long to name: it shrinks rather than hides.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              texts.mistake(_score, mistake),
              style: type.title(
                compact ? TitleSize.s19 : TitleSize.s32,
                color: context.tokens.error,
              ),
            ),
          ),
          Text(
            texts.place(_score, mistake),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: type.text(
              compact ? TextSize.s13 : TextSize.s17,
              weight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _picture(RunTexts texts, RunMistake m) {
    final l10n = texts.l10n;
    if (m.isSlow) {
      // The microphone answers later than a keyboard: its own window.
      final acoustic = _review.result.inputSource == 'microphone';
      final quick = acoustic
          ? ScoringWindows.waitGoodAcousticMs
          : ScoringWindows.waitGoodMs;
      final range = quick * 10 / 3;
      return DistanceGauge.since(
        needle: math.min(m.reactionMs / range, .96),
        good: quick / range,
        value: '${m.reactionMs.round()} ms',
        goodLabel: l10n.reviewQuick,
      );
    }
    switch (m.kind) {
      case MistakeKind.early || MistakeKind.late:
        const range = ScoringWindows.freeBindMs * 2;
        return DistanceGauge.around(
          needle: .5 + m.offsetMs / range,
          good: ScoringWindows.freePerfectMs / range,
          value: '${m.offsetMs.abs().round()} ms',
          goodLabel: l10n.timingOnBeat,
          otherSide: m.kind == MistakeKind.late
              ? l10n.markEarly
              : l10n.markLate,
        );
      case MistakeKind.shortHold:
        final note = _score.notes[m.expected.first.noteIndex];
        final beatMs =
            (_score.slotEnd(m.slot) - _score.slotStart(m.slot)) /
            math.max(1, _score.beatsAt(m.slot));
        return HeldLengths(
          written: l10n.reviewWritten,
          played: l10n.reviewPlayed,
          ratio: m.heldRatio,
          length: beatMs <= 0
              ? ''
              : texts.beats(note.durationMs * m.heldRatio / beatMs),
        );
      case MistakeKind.missed || MistakeKind.wrong:
        if (_score.isPercussion) {
          final pitch =
              (m.expected.isEmpty ? m.played! : m.expected.first).pitch;
          return KitPiecePicture(
            shape: kitPieceShapeOf(drumPieceIdOf(pitch)),
            missed: m.kind == MistakeKind.missed,
          );
        }
        ({int pitch, String name}) key(NoteJudgment j) =>
            (pitch: j.pitch, name: texts.keyName(_score, j));
        return KeysPicture(
          expected: m.expected.map(key).toList(),
          played: m.played == null ? null : key(m.played!),
        );
    }
  }

  Widget _measures(BuildContext context, bool roomy) {
    final texts = RunTexts(context);
    final l10n = texts.l10n;
    final compact = context.metrics.compact;
    final cells =
        _score.isPercussion && _score.measureCount <= MeasureOverview.maxCells;
    final heading = l10n.summaryAllMeasuresRedo(
      l10n.summaryAllMeasures(_score.measureCount),
      _score.isPercussion ? 'strokes' : (_review.allSlow ? 'slow' : 'notes'),
    );
    final slot = _score.slotOf(_elapsed);
    final measure = _score.measureOfSlot(slot);
    final length = _score.slotEnd(slot) - _score.slotStart(slot);
    final within = length <= 0
        ? 0.0
        : ((_elapsed - _score.slotStart(slot)) / length).clamp(0.0, 1.0);
    return Panel(
      padding: EdgeInsets.fromLTRB(
        compact ? 12 : 24,
        compact ? 14 : 18,
        compact ? 12 : 24,
        compact ? 0 : 4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!compact) ...[
            Text(
              heading,
              style: context.type.text(TextSize.s16, weight: FontWeight.w600),
            ),
            const SizedBox(height: 32),
          ],
          MeasureOverview(
            notes: _review.notesByMeasure,
            redo: _review.redoByMeasure,
            semanticLabel: heading,
            anyMeasure: true,
            onPaper: false,
            cells: cells,
            selected: (measure, measure),
            cursor: measure + within,
            height: compact
                ? 28
                : context.isUpright
                ? 110
                : (roomy ? 70 : 62),
            onSelected: _toMeasure,
          ),
        ],
      ),
    );
  }
}
