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

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../components/answer_tiles.dart';
import '../components/count_in.dart';
import '../courses/course_manifest.dart' show RhythmTapBlock, resolveInline;
import '../courses/lesson_rhythm.dart';
import '../courses/lesson_sounder.dart';
import '../l10n/gen/app_localizations.dart';
import '../layout/device_class.dart';
import '../painters/rhythm_bar_painter.dart';
import '../services/audio_service.dart';
import '../services/midi_service.dart';
import '../src/rust/api/midi.dart' show MidiEvent, MidiEventKind;
import '../state/player_data.dart' show metronomeBeatsCrossed;
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart' show TitleSize;
import 'lesson_frame.dart';
import 'state_timers.dart';

/// The pitch every tap sounds on — one fixed woodblock-like piano note, so the
/// learner hears *their* rhythm against the click, never a melody.
const int _tapPitch = 76;

/// A course `rhythmTap` step (change: add-notation-courses, schema v2): the
/// written rhythm above its beats, tapped on a large area with the metronome,
/// after one bar of count-in. When it has to be done again, the notes missed
/// are shown and the first words say which one.
///
/// Drawings: `Refonte-lecon-rythme-*`.
///
/// The widget only schedules and displays; every timed truth is the pure core:
/// [rhythmOnsets] says where the attacks fall, [metronomeBeatsCrossed] (steady
/// grid, shifted so count-in and pattern share one grid) says which clicks a
/// frame crosses, and [gradeSteadyTaps] says how the taps compare. A single
/// [Ticker] is the only clock — no periodic timers — so stopping it stops the
/// cadence outright, and [dispose] silences everything.
class RhythmTapView extends ConsumerStatefulWidget {
  const RhythmTapView({
    super.key,
    required this.block,
    required void Function({required bool flawless}) this.onCompleted,
  }) : onJudged = null;

  /// A single pass, for a test: nothing is said of it, and it is not done again.
  const RhythmTapView.once({
    super.key,
    required this.block,
    required ValueChanged<int> this.onJudged,
  }) : onCompleted = null;

  final RhythmTapBlock block;

  /// Called exactly once, when a pass succeeds. [flawless] only on the very
  /// first pass with every onset hit and no stray tap.
  final void Function({required bool flawless})? onCompleted;

  /// Called at the end of the single pass, with the notes missed and the taps in
  /// excess.
  final ValueChanged<int>? onJudged;

  @override
  ConsumerState<RhythmTapView> createState() => _RhythmTapViewState();
}

enum _Phase { intro, countIn, tapping, result }

class _RhythmTapViewState extends ConsumerState<RhythmTapView>
    with SingleTickerProviderStateMixin, StateTimers {
  late final Ticker _ticker;
  late final AudioService _audio;
  late final LessonSounder _sounder;

  late final ({List<double> onsetsMs, double totalMs}) _resolved = rhythmOnsets(
    pattern: widget.block.pattern,
    bpm: widget.block.bpm,
    beatType: widget.block.beatType,
  );

  double get _beatMs => 60000.0 / widget.block.bpm;
  double get _barMs => widget.block.beats * _beatMs;

  /// How far from its note a tap still counts, before or after. A delay common
  /// to all the taps is forgiven on top, see [gradeSteadyTaps].
  double get _windowMs => (0.25 * _beatMs).clamp(120.0, 260.0);

  _Phase _phase = _Phase.intro;

  /// A demo replay is running (intro only) — driven by the same ticker.
  bool _demo = false;

  /// Run clock in ms: the demo counts from 0, the exercise from −[_barMs]
  /// (count-in) through the pattern window.
  double _clockMs = 0;
  int _nextDemoOnset = 0;
  StreamSubscription<MidiEvent>? _sub;
  final List<double> _taps = [];

  /// Whether the player tapped while the bar was counted, too soon to count.
  bool _tooSoon = false;
  List<bool> _hit = const [];
  bool _passed = false;
  bool _everFailed = false;
  bool _completed = false;

  /// The beat being played, apart from the state: it lights a box of the
  /// drawing without building the step again at every frame.
  final ValueNotifier<int> _beat = ValueNotifier(-1);

  /// Beats left before the start, while counting in.
  int _left = 0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    // Capture the audio service so [dispose] never touches `ref` after the
    // provider scope has been torn down (the sanctioned audition pattern).
    _audio = ref.read(audioServiceProvider);
    _sounder = LessonSounder(_audio);
    // A connected instrument taps the rhythm too: any key is the pad. The
    // instrument already sounds, so the pad's synth tick is not layered on.
    _sub = ref.read(midiServiceProvider).events().listen((e) {
      if (e.kind == MidiEventKind.noteOn && e.velocity > 0) {
        _padTap(sound: false);
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _ticker.dispose();
    _beat.dispose();
    _sounder.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    final ms = elapsed.inMicroseconds / 1000.0;
    if (_demo) {
      _tickDemo(ms);
    } else {
      _tickExercise(ms - _barMs);
    }
  }

  void _tickDemo(double now) {
    final from = _clockMs;
    _clockMs = now;
    for (final b in _beatsCrossed(from, now)) {
      _audio.metronomeClick(accent: b.accent);
    }
    while (_nextDemoOnset < _resolved.onsetsMs.length &&
        _resolved.onsetsMs[_nextDemoOnset] <= now) {
      _sounder.tap(_tapPitch, durationMs: 150);
      _nextDemoOnset++;
    }
    if (now >= _resolved.totalMs + _beatMs / 2) {
      _ticker.stop();
      _beat.value = -1;
      setState(() => _demo = false);
    } else {
      _beat.value = _beatAt(now);
    }
  }

  void _tickExercise(double now) {
    final from = _clockMs;
    _clockMs = now;
    // Shifted by one bar so the count-in [−bar, 0) and the pattern sit on one
    // continuous grid: the first pattern beat is just the next accent.
    for (final b in _beatsCrossed(from + _barMs, now + _barMs)) {
      _audio.metronomeClick(accent: b.accent);
    }
    if (_phase == _Phase.countIn) {
      if (now >= 0) {
        setState(() => _phase = _Phase.tapping);
      } else if (_beatsLeft(now) case final left when left != _left) {
        setState(() => _left = left);
      }
    }
    if (now >= _resolved.totalMs + _beatMs / 2) {
      _ticker.stop();
      _beat.value = -1;
      _finish();
    } else {
      _beat.value = _beatAt(now);
    }
  }

  /// The beat of the rhythm playing at [now], or -1 outside of it.
  int _beatAt(double now) =>
      now < 0 || now >= _resolved.totalMs ? -1 : now ~/ _beatMs;

  int _beatsLeft(double now) =>
      (-now / _beatMs).ceil().clamp(1, widget.block.beats);

  List<({double timeMs, bool accent})> _beatsCrossed(double from, double to) =>
      metronomeBeatsCrossed(
        beats: widget.block.beats,
        bpm: widget.block.bpm,
        from: from,
        to: to,
      );

  void _playDemo() {
    _ticker.stop();
    _sounder.stopAll();
    _demo = true;
    _clockMs = 0;
    _nextDemoOnset = 0;
    setState(() {});
    _ticker.start();
  }

  void _start() {
    _ticker.stop();
    _sounder.stopAll();
    _demo = false;
    _taps.clear();
    _tooSoon = false;
    _hit = const [];
    _passed = false;
    _clockMs = -_barMs;
    _beat.value = -1;
    setState(() {
      _phase = _Phase.countIn;
      _left = widget.block.beats;
    });
    _ticker.start();
  }

  ({List<bool> hit, int extras}) _grade() => gradeSteadyTaps(
    onsetsMs: _resolved.onsetsMs,
    tapsMs: _taps,
    windowMs: _windowMs,
    beatMs: _beatMs,
  );

  void _finish() {
    final grade = _grade();
    final hits = grade.hit.where((h) => h).length;
    if (widget.onJudged case final onJudged?) {
      _completed = true;
      onJudged(_resolved.onsetsMs.length - hits + grade.extras);
      return;
    }
    final passed =
        hits / _resolved.onsetsMs.length >= widget.block.passRatio &&
        grade.extras <= 1;
    final flawless =
        passed &&
        !_everFailed &&
        hits == _resolved.onsetsMs.length &&
        grade.extras == 0;
    if (!passed) _everFailed = true;
    setState(() {
      _hit = grade.hit;
      _passed = passed;
      _phase = _Phase.result;
    });
    if (!passed) return;
    _sounder.chime();
    after(const Duration(milliseconds: 450), () {
      if (_completed) return;
      _completed = true;
      widget.onCompleted!(flawless: flawless);
    });
  }

  void _padTap({bool sound = true}) {
    if (_completed) return;
    final open = switch (_phase) {
      _Phase.tapping => true,
      // A first note played a little ahead falls in the last beat counted.
      // Anything earlier is the player counting along.
      _Phase.countIn => _clockMs >= _resolved.onsetsMs.first - _windowMs,
      _ => false,
    };
    if (!open) {
      _tooSoon |= _phase == _Phase.countIn;
      return;
    }
    _taps.add(_clockMs);
    if (sound) _sounder.tap(_tapPitch, durationMs: 90);
    // The notes tapped in time are marked at once; the others wait for the end.
    setState(() => _hit = _grade().hit);
  }

  /// What the player reads above the rhythm.
  String _prompt(AppLocalizations l10n, String asked) => switch (_phase) {
    _ when widget.onJudged != null => asked,
    _Phase.countIn when widget.block.pattern.first.rest =>
      l10n.lessonCountInRest,
    _Phase.countIn => l10n.lessonCountIn,
    _Phase.tapping => l10n.lessonTapWithMetronome,
    _Phase.result when !_passed => _toRedo(l10n),
    _ => asked.isEmpty ? l10n.lessonYourTurn : asked,
  };

  String _toRedo(AppLocalizations l10n) {
    if (_taps.isEmpty) {
      return _tooSoon ? l10n.lessonTapsTooSoon : l10n.lessonTapsNone;
    }
    final missed = [
      for (final (i, hit) in _hit.indexed)
        if (!hit) i + 1,
    ];
    return switch (missed) {
      [] => l10n.lessonTapsExtra,
      [final only] => l10n.lessonTapMissed('$only'),
      _ when _taps.length >= _hit.length => l10n.lessonTapsUneven,
      _ => l10n.lessonTapsMissed(missed.length),
    };
  }

  List<Answer> _answers(AppLocalizations l10n) => switch (_phase) {
    _Phase.tapping => [
      Answer(
        key: const Key('rhythm-pad'),
        label: l10n.lessonTapHere,
        onPressed: _padTap,
        onTouched: _padTap,
        tone: AnswerTone.main,
      ),
    ],
    _Phase.result when _passed => [
      Answer(
        label: l10n.lessonWellDone,
        onPressed: null,
        tone: AnswerTone.right,
      ),
    ],
    _ => [
      if (widget.onJudged == null)
        Answer(
          key: const Key('rhythm-listen'),
          label: l10n.lessonListen,
          icon: Icons.volume_up,
          onPressed: _playDemo,
        ),
      if (_phase == _Phase.intro)
        Answer(
          key: const Key('rhythm-start'),
          label: l10n.lessonStart,
          icon: Icons.play_arrow,
          onPressed: _start,
          tone: AnswerTone.main,
        )
      else
        Answer(
          key: const Key('rhythm-retry'),
          label: l10n.lessonTryAgain,
          icon: Icons.replay,
          onPressed: _start,
          tone: AnswerTone.main,
        ),
    ],
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final compact = context.metrics.compact;
    final block = widget.block;
    final large = _phase == _Phase.tapping;
    return LessonFrame(
      prompt: _prompt(l10n, resolveInline(block.prompt, lang)),
      bodyLeast: compact ? 140 : 250,
      body: _RhythmBar(
        block: block,
        onTouched: _padTap,
        beat: _beat,
        verdict: _hit,
        // With no tap at all, there is no note to blame.
        judged: _phase == _Phase.result && !_passed && _taps.isNotEmpty,
      ),
      answerKind: LessonAnswerKind.keyboard,
      answer: _phase == _Phase.countIn
          ? CountIn(
              key: const Key('rhythm-count-in'),
              beats: block.beats,
              left: _left,
              onTouched: _padTap,
            )
          : AnswerTiles(
              size: large
                  ? (compact ? TitleSize.s28 : TitleSize.s46)
                  : (compact ? TitleSize.s22 : TitleSize.s34),
              weight: large ? FontWeight.w800 : FontWeight.w700,
              answers: _answers(l10n),
            ),
    );
  }
}

/// The written rhythm over its beats.
class _RhythmBar extends StatelessWidget {
  const _RhythmBar({
    required this.block,
    required this.onTouched,
    required this.beat,
    required this.verdict,
    required this.judged,
  });

  final RhythmTapBlock block;

  /// Called as soon as a finger lands on it: the numbered beats look like keys,
  /// so tapping the rhythm on them counts as on the pad.
  final VoidCallback onTouched;
  final ValueListenable<int> beat;
  final List<bool> verdict;
  final bool judged;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        Gaps.xxl,
        0,
        Gaps.xxl,
        // Clear of "back" and "skip" on a phone, where the bar is wide.
        switch (drawnFormatOf(context)) {
          DeviceClass.phone => 54,
          DeviceClass.tablet => 144,
          DeviceClass.desktop => 110,
        },
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: compact ? 560 : 920),
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (_) => onTouched(),
            child: CustomPaint(
              key: const Key('rhythm-bar'),
              size: Size.infinite,
              painter: RhythmBarPainter(
                tokens: context.tokens,
                compact: compact,
                pattern: block.pattern,
                beats: block.beats,
                beatType: block.beatType,
                beat: beat,
                verdict: verdict,
                judged: judged,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
