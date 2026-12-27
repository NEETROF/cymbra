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

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../components/answer_tiles.dart';
import '../components/paper_actions.dart';
import '../courses/course_manifest.dart';
import '../courses/lesson_rhythm.dart';
import '../courses/lesson_sounder.dart';
import '../l10n/gen/app_localizations.dart';
import '../services/audio_service.dart';
import '../state/note_label.dart' show NoteFigure;
import '../painters/lesson_path_painter.dart' show QuietStaffPainter;
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'lesson_frame.dart';
import 'lesson_staff.dart';

/// A course `earChoice` exercise (change: add-notation-courses, schema v2):
/// listen to a short sequence, then answer a choice question about it.
///
/// The sequence plays by itself once shortly after the step opens, and the
/// large button plays it again as often as wanted: the ear is the whole
/// exercise, so listening again costs nothing. A wrong answer turns red, costs
/// `flawless` and plays the sequence once more. The right one turns green and,
/// when the block asks to `reveal`, the notes take the place of the button, so
/// the eye confirms what the ear heard. All sound goes through the
/// [LessonSounder] captured in `initState`, so nothing rings past the widget;
/// [onCompleted] fires exactly once.
///
/// Drawings: `Refonte-lecon-oreille-*`.
class EarChoiceView extends ConsumerStatefulWidget {
  const EarChoiceView({
    super.key,
    required this.block,
    required this.onCompleted,
  });

  final EarChoiceBlock block;

  /// Called exactly once, when the right choice has been picked. `flawless` is
  /// false if any wrong chip was tapped along the way.
  final void Function({required bool flawless}) onCompleted;

  @override
  ConsumerState<EarChoiceView> createState() => _EarChoiceViewState();
}

class _EarChoiceViewState extends ConsumerState<EarChoiceView> {
  late final LessonSounder _sounder;
  final Set<Timer> _timers = {};
  String? _wrongId; // chip currently flashing the error fill
  bool _missed = false;
  bool _done = false;

  bool _completed = false;

  @override
  void initState() {
    super.initState();
    // Capture the service here (sanctioned audition-widget pattern): dispose
    // can then silence everything without touching ref.
    _sounder = LessonSounder(ref.read(audioServiceProvider));
    // Auto-play once shortly after mount — the learner should not have to find
    // the button before the exercise makes sense.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _after(const Duration(milliseconds: 400), _play);
    });
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    _sounder.dispose();
    super.dispose();
  }

  /// A cancellable delay that never fires past [dispose].
  void _after(Duration d, VoidCallback fn) {
    late final Timer t;
    t = Timer(d, () {
      _timers.remove(t);
      if (mounted) fn();
    });
    _timers.add(t);
  }

  void _play() {
    _sounder.playSequence(
      [for (final n in widget.block.notes) n.midi],
      gapMs: widget.block.gapMs,
      harmonic: widget.block.harmonic,
    );
  }

  void _choose(EarOption option) {
    if (_done) return;
    if (option.id == widget.block.answerId) {
      setState(() => _done = true);
      _sounder.chime();
      // With the staff reveal on, hold long enough to actually READ what was
      // heard — eye and ear must meet before the lesson moves on.
      final hold = widget.block.reveal
          ? const Duration(seconds: 3)
          : const Duration(milliseconds: 450);
      _after(hold, () {
        if (_completed) return;
        _completed = true;
        widget.onCompleted(flawless: !_missed);
      });
      return;
    }
    setState(() {
      _missed = true;
      _wrongId = option.id;
    });
    _after(const Duration(milliseconds: 350), () {
      setState(() => _wrongId = null);
    });
    // Replay once so the learner hears again what they just misjudged.
    _after(const Duration(milliseconds: 400), _play);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final b = widget.block;
    final prompt = resolveInline(b.prompt, lang);
    return LessonFrame(
      prompt: prompt.isEmpty ? l10n.lessonYourTurn : prompt,
      body: _done && b.reveal
          ? LessonStaff(
              clef: b.notes.first.nearestClef,
              elements: [
                for (final n in b.notes)
                  LessonStaffElement(
                    pitch: n,
                    fig: const RhythmFigure(NoteFigure.quarter),
                  ),
              ],
              marks: {
                for (var i = 0; i < b.notes.length; i++) i: StaffMark.right,
              },
              labels: true,
            )
          : _EarDisc(missed: _missed, onPressed: _play),
      answer: AnswerTiles(
        answers: [
          for (final option in b.choices)
            Answer(
              key: Key('earchoice-chip-${option.id}'),
              label: resolveInline(option.label, lang),
              onPressed: () => _choose(option),
              tone: _done && option.id == b.answerId
                  ? AnswerTone.right
                  : _wrongId == option.id
                  ? AnswerTone.wrong
                  : AnswerTone.neutral,
            ),
        ],
      ),
    );
  }
}

/// The button that plays the notes, in the middle of an empty staff.
class _EarDisc extends StatelessWidget {
  const _EarDisc({required this.missed, required this.onPressed});

  final bool missed;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: compact ? 34 : 48),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: compact ? Gaps.sm : 28,
        children: [
          Flexible(
            child: LayoutBuilder(
              builder: (context, room) {
                final diameter = math.min(
                  compact ? 104.0 : 190.0,
                  room.maxHeight,
                );
                return SizedBox(
                  width: double.infinity,
                  height: diameter,
                  child: CustomPaint(
                    painter: QuietStaffPainter(
                      color: context.tokens.line,
                      space: diameter * .137,
                      gap: diameter * .72,
                    ),
                    child: Center(
                      child: RoundAction(
                        key: const Key('earchoice-listen'),
                        icon: Icons.volume_up,
                        label: l10n.lessonListen,
                        onPressed: onPressed,
                        main: true,
                        diameter: diameter,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Semantics(
            liveRegion: missed,
            child: Text(
              missed ? l10n.lessonAlmost : l10n.lessonEarHint,
              textAlign: TextAlign.center,
              style: context.type.text(
                compact ? TextSize.s14 : TextSize.s18,
                weight: missed ? FontWeight.w600 : FontWeight.w500,
                color: missed ? context.tokens.error : context.tokens.mutedText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
