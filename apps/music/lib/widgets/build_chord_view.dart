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

import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../components/paper_actions.dart';
import '../courses/course_manifest.dart';
import '../courses/lesson_sounder.dart';
import '../l10n/gen/app_localizations.dart';
import '../layout/device_class.dart';
import '../services/audio_service.dart';
import '../services/midi_service.dart';
import '../src/rust/api/midi.dart' show MidiEvent, MidiEventKind;
import '../theme/cymbra_metrics.dart';
import 'lesson_frame.dart';
import 'lesson_keyboard.dart';

/// A course `buildChord` step (change: add-notation-courses, schema v2): the
/// learner *toggles* keys on the keyboard (on-screen taps or a MIDI
/// instrument) to assemble [BuildChordBlock.notes]. The selection is
/// persistent, unlike a press.
///
/// Once as many keys are selected as the chord has notes, the attempt
/// auto-validates and is always **strummed**: a right chord plays itself as a
/// reward, a wrong one plays what the learner actually built so the error is
/// heard, not just marked. After a failed attempt the stray keys leave with
/// their coral flash while the correct picks stay selected — progress is
/// kept, the mistake never lingers looking "pressed". [onCompleted] fires
/// exactly once, after the completion convention (check mark, chime, short
/// pause).
///
/// Drawings: `Refonte-lecon-accord-*`.
class BuildChordView extends ConsumerStatefulWidget {
  const BuildChordView({
    super.key,
    required this.block,
    required this.onCompleted,
  });

  final BuildChordBlock block;

  /// Called exactly once, when the exact chord has been built; [flawless] is
  /// false when any wrong full set was validated along the way.
  final void Function({required bool flawless}) onCompleted;

  @override
  ConsumerState<BuildChordView> createState() => _BuildChordViewState();
}

class _BuildChordViewState extends ConsumerState<BuildChordView> {
  /// Captured in [initState] (audition-widget pattern) so [dispose] can
  /// silence and cancel everything without touching `ref`.
  late final LessonSounder _sounder;

  late final Set<int> _targets = {for (final p in widget.block.notes) p.midi};

  // The painter compares sets by identity, so every change assigns a FRESH
  // Set instance rather than mutating in place.
  Set<int> _selection = const {};
  Set<int> _wrong = const {};

  /// Failed attempts, and the stray keys of the last one: from the second
  /// attempt on, they are named until the next key.
  int _misses = 0;
  Set<int> _strays = const {};

  StreamSubscription<MidiEvent>? _sub;
  final Set<Timer> _timers = {};

  /// True while a wrong attempt strums/flashes — input is briefly ignored so
  /// overlapping validations can't stack.
  bool _validating = false;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _sounder = LessonSounder(ref.read(audioServiceProvider));
    // A connected MIDI instrument only adds keys: a chord is played whole, so
    // the notes already found come again and must not be taken away. It makes
    // its own sound, so no app-synth tap is layered on top.
    _sub = ref.read(midiServiceProvider).events().listen((e) {
      if (e.kind == MidiEventKind.noteOn && e.velocity > 0) {
        _add(e.pitch);
      }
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

  /// A cancellable delay that never fires past [dispose].
  void _after(Duration d, VoidCallback fn) {
    late final Timer t;
    t = Timer(d, () {
      _timers.remove(t);
      if (mounted) fn();
    });
    _timers.add(t);
  }

  void _toggle(int pitch) {
    if (_done || _validating) return;
    _sounder.tap(pitch);
    _select(
      _selection.contains(pitch)
          ? ({..._selection}..remove(pitch))
          : {..._selection, pitch},
    );
  }

  void _add(int pitch) {
    if (_done || _validating || _selection.contains(pitch)) return;
    _select({..._selection, pitch});
  }

  void _select(Set<int> selection) {
    setState(() {
      _selection = selection;
      _strays = const {};
    });
    if (_selection.length >= _targets.length) _validate();
  }

  void _validate() {
    if (setEquals(_selection, _targets)) {
      setState(() => _done = true);
      final chord = _targets.toList()..sort();
      _sounder.playSequence(
        chord,
        gapMs: 90,
        noteMs: 500,
        onDone: () {
          _sounder.chime();
          _after(
            const Duration(milliseconds: 450),
            () => widget.onCompleted(flawless: _misses == 0),
          );
        },
      );
    } else {
      _misses++;
      _validating = true;
      // Flash only the keys that don't belong, in the ERROR colour — a wrong
      // note must never look validated.
      setState(() {
        _wrong = {..._selection.difference(_targets)};
        _strays = _wrong;
      });
      // Strum what was actually built, so the learner hears *why* it's wrong.
      _sounder.playSequence(_selection.toList()..sort(), gapMs: 90);
      _after(const Duration(milliseconds: 600), () {
        setState(() {
          _wrong = const {};
          // The strays leave the keyboard with their flash; the right picks
          // stay. Progress is kept — the mistake is not.
          _selection = {..._selection.intersection(_targets)};
          _validating = false;
        });
      });
    }
  }

  /// The chord's own spelling when the key belongs to it.
  String _nameOf(BuildContext context, int pitch) {
    final notes = widget.block.notes;
    for (final note in notes) {
      if (note.midi == pitch) return lessonNoteName(context, note.name);
    }
    return lessonKeyName(
      context,
      pitch,
      flat: notes.any((note) => note.alter < 0),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final compact = context.metrics.compact;
    final notes = widget.block.notes;
    final asked = resolveInline(widget.block.prompt, lang);
    String names(Iterable<int> pitches) =>
        [for (final pitch in pitches) _nameOf(context, pitch)].join(', ');
    final named = _misses >= 2 && _strays.isNotEmpty;
    return LessonFrame(
      promptStart: named
          ? l10n.lessonWasNote(names(_strays.toList()..sort()))
          : null,
      prompt: named
          ? l10n.lessonStillToFind(
              names([
                for (final note in notes)
                  if (!_selection.contains(note.midi)) note.midi,
              ]),
            )
          : (asked.isEmpty ? l10n.lessonYourTurn : asked),
      body: Padding(
        padding: EdgeInsets.fromLTRB(
          Gaps.xxl,
          Gaps.sm,
          Gaps.xxl,
          compact ? 24 : 56,
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            spacing: compact ? 20 : 44,
            children: [
              for (final note in notes)
                FoundDisc(
                  label: _nameOf(context, note.midi),
                  found: _selection.contains(note.midi),
                  diameter: switch (drawnFormatOf(context)) {
                    DeviceClass.phone => 78,
                    DeviceClass.tablet => 170,
                    DeviceClass.desktop => 150,
                  },
                ),
            ],
          ),
        ),
      ),
      answerKind: LessonAnswerKind.keyboard,
      answer: LessonKeyboard(
        paintKey: const Key('buildchord-keyboard'),
        rangeTargets: _targets,
        selected: _done ? const {} : _selection,
        correct: _done ? _targets : const {},
        wrong: named ? _strays : _wrong,
        labels: {
          for (final pitch in {..._selection, if (named) ..._strays})
            pitch: _nameOf(context, pitch),
        },
        onKeyDown: _toggle,
      ),
    );
  }
}
