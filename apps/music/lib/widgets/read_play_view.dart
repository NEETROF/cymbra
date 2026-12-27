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

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../courses/course_manifest.dart';
import '../courses/lesson_pitch.dart';
import '../courses/lesson_rhythm.dart';
import '../courses/lesson_sounder.dart';
import '../l10n/gen/app_localizations.dart';
import '../services/audio_service.dart';
import '../services/midi_service.dart';
import '../src/rust/api/midi.dart' show MidiEvent, MidiEventKind;
import '../state/note_label.dart';
import 'lesson_frame.dart';
import 'lesson_keyboard.dart';
import 'lesson_staff.dart';

/// A course `readPlay` step (change: add-notation-courses, schema v2): read one
/// or more notes on a [LessonStaff] and play them on the on-screen keyboard or
/// a connected MIDI instrument — the core staff→key exercise, in the three
/// shapes of [ReadPlayMode] (a one-at-a-time drill, an in-order melody, an
/// any-order chord set).
///
/// A wrong key is never punished with lost progress: it flashes, is *heard*
/// (screen taps sound through [LessonSounder]; a real instrument already sounds
/// acoustically, so MIDI input is deliberately not echoed), and only costs the
/// `flawless` flag reported to [onCompleted]. From the second miss on the same
/// note, the wrong key is named and stays red until the next one. Help on the
/// awaited keys follows [ReadPlayBlock.labels]: shown from the start, revealed
/// with that second miss, or never.
///
/// Drawings: `Refonte-lecon-jouer-*`, `Refonte-lecon-aide-*`.
class ReadPlayView extends ConsumerStatefulWidget {
  const ReadPlayView({
    super.key,
    required this.block,
    required this.onCompleted,
  });

  final ReadPlayBlock block;

  /// Called exactly once, when every note has been played; [flawless] is false
  /// as soon as a single wrong key was pressed at any point.
  final void Function({required bool flawless}) onCompleted;

  @override
  ConsumerState<ReadPlayView> createState() => _ReadPlayViewState();
}

class _ReadPlayViewState extends ConsumerState<ReadPlayView> {
  /// Non-empty by construction: the manifest parser declines a `readPlay`
  /// block without notes.
  late final List<LessonPitch> _notes = widget.block.notes;

  late final LessonSounder _sounder;
  StreamSubscription<MidiEvent>? _sub;
  final Set<Timer> _timers = {};

  /// Next note to play (drill and melody); notes before it are done.
  int _index = 0;

  /// Notes validated in `set` mode — indexes, not pitches, so a duplicated
  /// pitch in a chord still needs each of its entries.
  final Set<int> _doneIndexes = {};

  /// Momentary press flash on the keyboard (a right press).
  final Set<int> _held = {};

  /// Momentary coral flash on a judged-wrong key — a mistake must never wear
  /// a neutral or success colour.
  final Set<int> _wrongFlash = {};

  /// Wrong keys pressed on the *current* target — two of them reveal the
  /// note-name help in [LessonLabelMode.afterMiss].
  int _missStreak = 0;
  bool _flawed = false;

  /// The wrong key being named, until the next key.
  int? _named;

  /// Drill only: the short tertiary flash between a correct key and the queue
  /// advancing, during which input sounds but is not judged.
  bool _advancing = false;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    // Capture the service now: dispose() must not touch ref.
    _sounder = LessonSounder(ref.read(audioServiceProvider));
    // Listen to a connected MIDI instrument too, not just on-screen taps.
    _sub = ref.read(midiServiceProvider).events().listen((e) {
      if (e.kind == MidiEventKind.noteOn && e.velocity > 0) {
        _play(e.pitch, fromScreen: false);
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

  /// A cancellable delay that never leaks a timer past [dispose].
  void _after(Duration d, VoidCallback fn) {
    late final Timer t;
    t = Timer(d, () {
      _timers.remove(t);
      if (mounted) fn();
    });
    _timers.add(t);
  }

  void _play(int pitch, {required bool fromScreen}) {
    if (_done) return;
    // Screen taps must be heard; a MIDI instrument already sounds acoustically,
    // so echoing it would double every note.
    if (fromScreen) _sounder.tap(pitch);
    // Judge before flashing: a wrong key flashes coral, never a colour that
    // could read as accepted. Free presses during the validation beat stay
    // neutral.
    final setIdx = widget.block.mode == ReadPlayMode.set
        ? _matchInSet(pitch)
        : null;
    final wrong =
        !_advancing &&
        (widget.block.mode == ReadPlayMode.set
            ? setIdx == null
            : pitch != _notes[_index.clamp(0, _notes.length - 1)].midi);
    final flash = wrong ? _wrongFlash : _held;
    setState(() {
      _named = null;
      flash.add(pitch);
    });
    _after(const Duration(milliseconds: 260), () {
      setState(() => flash.remove(pitch));
    });
    if (_advancing) return;

    if (widget.block.mode == ReadPlayMode.set) {
      if (setIdx == null) {
        _miss(pitch);
        return;
      }
      setState(() => _doneIndexes.add(setIdx));
      if (_doneIndexes.length == _notes.length) _complete();
      return;
    }

    if (wrong) {
      _miss(pitch);
      return;
    }
    if (widget.block.mode == ReadPlayMode.drill) {
      // Let the learner *see* the note validate on the staff before it is
      // replaced by the next one.
      setState(() => _advancing = true);
      _after(const Duration(milliseconds: 350), _advance);
    } else {
      _advance();
    }
  }

  void _advance() {
    setState(() {
      _advancing = false;
      _index++;
      _missStreak = 0;
    });
    if (_index >= _notes.length) _complete();
  }

  void _miss(int pitch) {
    setState(() {
      _flawed = true;
      _missStreak++;
      if (_missStreak >= 2) _named = pitch;
    });
  }

  /// The first not-yet-validated `set` entry sounding as [pitch], or null.
  int? _matchInSet(int pitch) {
    for (var i = 0; i < _notes.length; i++) {
      if (!_doneIndexes.contains(i) && _notes[i].midi == pitch) return i;
    }
    return null;
  }

  void _complete() {
    if (_done) return;
    setState(() => _done = true);
    _sounder.chime();
    _after(const Duration(milliseconds: 450), () {
      widget.onCompleted(flawless: !_flawed);
    });
  }

  /// The note the staff centres on in drill mode (the last one once done).
  LessonPitch get _current => _notes[_index.clamp(0, _notes.length - 1)];

  LessonClef get _clef =>
      widget.block.clef ??
      (widget.block.mode == ReadPlayMode.drill ? _current : _notes.first)
          .nearestClef;

  List<LessonStaffElement> _staffElements() {
    const fig = RhythmFigure(NoteFigure.quarter);
    if (widget.block.mode == ReadPlayMode.drill) {
      return [LessonStaffElement(pitch: _current, fig: fig)];
    }
    return [for (final p in _notes) LessonStaffElement(pitch: p, fig: fig)];
  }

  Map<int, StaffMark> _marks() => switch (widget.block.mode) {
    ReadPlayMode.drill => {if (_advancing || _done) 0: StaffMark.right},
    ReadPlayMode.melody => {
      for (var i = 0; i < _index; i++) i: StaffMark.right,
      if (_index < _notes.length) _index: StaffMark.current,
    },
    ReadPlayMode.set => {for (final i in _doneIndexes) i: StaffMark.right},
  };

  /// The keys awaited right now.
  Set<int> _required() {
    if (_done || _advancing || _index >= _notes.length) return {};
    if (widget.block.mode == ReadPlayMode.set) {
      return {
        for (var i = 0; i < _notes.length; i++)
          if (!_doneIndexes.contains(i)) _notes[i].midi,
      };
    }
    return {_notes[_index].midi};
  }

  /// Whether the awaited keys are shown, per [ReadPlayBlock.labels].
  bool get _helped => switch (widget.block.labels) {
    LessonLabelMode.always => true,
    LessonLabelMode.afterMiss => _missStreak >= 2,
    LessonLabelMode.never => false,
  };

  /// A wrong key takes the spelling the exercise uses.
  String _wrongName(BuildContext context, int pitch) => lessonKeyName(
    context,
    pitch,
    flat: widget.block.keyFifths < 0 || _notes.any((note) => note.alter < 0),
  );

  /// The sentence that names the wrong key.
  String? _wasNote(BuildContext context) {
    final named = _named;
    if (named == null) return null;
    final l10n = AppLocalizations.of(context);
    final name = _wrongName(context, named);
    // The right name, an octave away.
    return _required().any((pitch) => pitch % 12 == named % 12)
        ? l10n.lessonWasOtherNote(name)
        : l10n.lessonWasNote(name);
  }

  String _prompt(BuildContext context) {
    final asked = resolveInline(
      widget.block.prompt,
      Localizations.localeOf(context).languageCode,
    );
    if (_named == null || !_helped) return asked;
    final l10n = AppLocalizations.of(context);
    if (widget.block.mode == ReadPlayMode.set) {
      return l10n.lessonStillToFind(
        [
          for (final (i, note) in _notes.indexed)
            if (!_doneIndexes.contains(i)) lessonNoteName(context, note.name),
        ].join(', '),
      );
    }
    return l10n.lessonHereIs(
      lessonNoteName(context, _current.name),
      l10n.lessonNotePlace(staffPlaceOf(_current.staffStep(_clef))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final block = widget.block;
    final named = _named;
    final namedLabel = named == null
        ? const <int, String>{}
        : {named: _wrongName(context, named)};
    final required = _required();
    final hinted = _helped ? required : const <int>{};
    return LessonFrame(
      promptStart: _wasNote(context),
      prompt: _prompt(context),
      body: LessonStaff(
        clef: _clef,
        keyFifths: block.keyFifths,
        elements: _staffElements(),
        marks: _marks(),
        stacked: block.mode == ReadPlayMode.set,
        scale: block.mode == ReadPlayMode.melody
            ? LessonStaffScale.picture
            : LessonStaffScale.exercise,
      ),
      answerKind: LessonAnswerKind.keyboard,
      answer: LessonKeyboard(
        paintKey: const Key('readplay-keyboard'),
        rangeTargets: [for (final p in _notes) p.midi],
        correct: _held,
        hinted: hinted,
        wrong: {..._wrongFlash, ?named},
        labels: {
          for (final note in _notes)
            if (hinted.contains(note.midi))
              note.midi: lessonNoteName(context, note.name),
          ...namedLabel,
        },
        onKeyDown: (pitch) => _play(pitch, fromScreen: true),
      ),
    );
  }
}

/// The place of a note for `lessonNotePlace`, from its half spaces above the
/// lowest line.
String staffPlaceOf(int step) => switch (step) {
  < -1 => 'below',
  -1 => 'justBelow',
  9 => 'justAbove',
  > 9 => 'above',
  _ => step.isEven ? 'line${step ~/ 2 + 1}' : 'space${step ~/ 2 + 1}',
};
