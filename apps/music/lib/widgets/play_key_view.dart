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

import '../courses/lesson_sounder.dart';
import '../services/audio_service.dart';
import '../services/midi_service.dart';
import '../src/rust/api/midi.dart' show MidiEvent, MidiEventKind;
import '../painters/lesson_keyboard_painter.dart';
import '../painters/piano_layout.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import 'lesson_frame.dart';
import 'lesson_keyboard.dart';

/// A course `playKey` step (change: add-notation-courses): asks the user to play
/// the target [notes] and validates the input from **the on-screen keyboard or a
/// connected MIDI instrument** (the same seams the game uses). When every target
/// note has been played it calls [onSatisfied] (the lesson advances) — but the
/// player's Next is always a non-blocking skip, so a stuck user is never trapped.
///
/// Any other key is only named: the picture already shows the right one.
///
/// Drawings: `Refonte-lecon-touche-*`.
class PlayKeyView extends ConsumerStatefulWidget {
  const PlayKeyView({
    super.key,
    required this.notes,
    required this.prompt,
    required this.onSatisfied,
  });

  final List<int> notes;
  final String prompt;
  final VoidCallback onSatisfied;

  @override
  ConsumerState<PlayKeyView> createState() => _PlayKeyViewState();
}

class _PlayKeyViewState extends ConsumerState<PlayKeyView> {
  late final Set<int> _targets = widget.notes.toSet();

  /// Middle C is asked for as the C nearest the middle: two octaves around it
  /// are shown when they hold every key, not two octaves starting on it.
  late final Set<int> _shown = {
    ..._targets,
    if (_targets.every((pitch) => pitch >= 48 && pitch < 72)) 48,
  };
  final Set<int> _hit = {};
  final Set<int> _held = {}; // keys just pressed, named for a moment
  StreamSubscription<MidiEvent>? _sub;
  final Set<Timer> _timers = {};
  late final LessonSounder _sounder;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    // On-screen taps must sound — the app is an instrument even mid-lesson.
    // (A MIDI instrument is heard acoustically, so its input is not re-voiced.)
    _sounder = LessonSounder(ref.read(audioServiceProvider));
    // Listen to a connected MIDI instrument too, not just on-screen taps.
    _sub = ref.read(midiServiceProvider).events().listen((e) {
      if (e.kind == MidiEventKind.noteOn && e.velocity > 0) _play(e.pitch);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    for (final t in _timers) {
      t.cancel();
    }
    _sounder.dispose();
    super.dispose();
  }

  /// A cancellable delay that never leaks a timer past [dispose].
  void _after(Duration d, VoidCallback fn) {
    late final Timer t;
    t = Timer(d, () {
      _timers.remove(t);
      if (mounted) fn();
    });
    _timers.add(t);
  }

  void _play(int pitch) {
    if (_done) return;
    setState(() => _held.add(pitch));
    _after(const Duration(milliseconds: 600), () {
      setState(() => _held.remove(pitch));
    });
    if (!_targets.contains(pitch)) return;
    setState(() => _hit.add(pitch));
    if (_hit.containsAll(_targets) && !_done) {
      _done = true;
      _after(const Duration(milliseconds: 450), widget.onSatisfied);
    }
  }

  @override
  Widget build(BuildContext context) => LessonFrame(
    prompt: widget.prompt,
    body: _KeyPicture(targets: _targets, found: _hit),
    answerKind: LessonAnswerKind.keyboard,
    answer: LessonKeyboard(
      paintKey: const Key('playkey-keyboard'),
      rangeTargets: _shown,
      hinted: _held.difference(_targets),
      correct: _hit,
      labels: {
        for (final pitch in {..._hit, ..._held})
          pitch: lessonKeyName(context, pitch),
      },
      onKeyDown: (pitch) {
        _sounder.tap(pitch);
        _play(pitch);
      },
    ),
  );
}

/// The few keys around the ones to play, larger than on the keyboard, so that
/// the player recognises the place.
class _KeyPicture extends StatelessWidget {
  const _KeyPicture({required this.targets, required this.found});

  final Set<int> targets;
  final Set<int> found;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    // One white key before the first target, five or more in all.
    var low = targets.reduce(math.min) - 1;
    if (PianoLayout.isBlack(low)) low--;
    var high = math.max(targets.reduce(math.max) + 1, low);
    int whites() => [
      for (var p = low; p <= high; p++)
        if (!PianoLayout.isBlack(p)) p,
    ].length;
    while (whites() < 5 || PianoLayout.isBlack(high)) {
      high++;
    }
    low = math.max(low, 21);
    high = math.min(high, 108);
    return Padding(
      padding: EdgeInsets.only(
        left: Gaps.xxl,
        right: Gaps.xxl,
        top: Gaps.sm,
        bottom: compact ? 36 : 28,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: compact
              ? const BoxConstraints(maxWidth: 300, maxHeight: 120)
              : const BoxConstraints(maxWidth: 560, maxHeight: 300),
          child: LayoutBuilder(
            builder: (context, room) => CustomPaint(
              size: room.biggest,
              painter: LessonKeyboardPainter(
                tokens: context.tokens,
                layout: PianoLayout(
                  lowPitch: low,
                  highPitch: high,
                  width: room.maxWidth,
                ),
                compact: compact,
                enlarged: true,
                selected: targets.difference(found),
                correct: {...found},
                labels: {
                  for (final pitch in targets)
                    pitch: lessonKeyName(context, pitch),
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
