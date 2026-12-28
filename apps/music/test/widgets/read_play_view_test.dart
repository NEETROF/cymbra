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

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/courses/course_manifest.dart';
import 'package:music/courses/lesson_pitch.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/painters/lesson_keyboard_painter.dart';
import 'package:music/services/audio_service.dart';
import 'package:music/services/midi_service.dart';
import 'package:music/widgets/lesson_staff.dart';
import 'package:music/widgets/read_play_view.dart';

import '../support/fakes.dart';
import '../support/lesson_driver.dart';

ReadPlayBlock block(
  List<String> notes, {
  ReadPlayMode mode = ReadPlayMode.drill,
  LessonLabelMode labels = LessonLabelMode.afterMiss,
}) => ReadPlayBlock(
  notes: [for (final n in notes) LessonPitch.parse(n)!],
  mode: mode,
  labels: labels,
  prompt: const {'en': 'Play what you read', 'fr': 'Jouez ce qui est écrit'},
);

LessonKeyboardPainter painterOf(WidgetTester tester) =>
    LessonDriver(tester).keyboard('readplay-keyboard');

LessonStaff staffOf(WidgetTester tester) =>
    tester.widget<LessonStaff>(find.byType(LessonStaff));

/// Taps the on-screen key for [pitch].
Future<void> tapKey(WidgetTester tester, int pitch) =>
    LessonDriver(tester).press('readplay-keyboard', pitch);

void main() {
  Future<({FakeMidiService midi, RecordingAudioService audio, List<bool> done})>
  pumpView(WidgetTester tester, ReadPlayBlock b) async {
    final midi = FakeMidiService();
    addTearDown(midi.close);
    final audio = RecordingAudioService();
    final done = <bool>[];
    final container = ProviderContainer(
      overrides: [
        audioServiceProvider.overrideWithValue(audio),
        midiServiceProvider.overrideWithValue(midi),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('fr'),
          home: Scaffold(
            body: ReadPlayView(
              block: b,
              onCompleted: ({required bool flawless}) => done.add(flawless),
            ),
          ),
        ),
      ),
    );
    return (midi: midi, audio: audio, done: done);
  }

  /// Lets every short timer (press flash, drill flash, chime, completion)
  /// elapse so no test ends with a pending timer.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 2));
  }

  testWidgets('drill advances on correct taps and completes flawless', (
    tester,
  ) async {
    final h = await pumpView(tester, block(['C4', 'D4']));
    expect(find.text('Jouez ce qui est écrit'), findsOneWidget);
    expect(staffOf(tester).elements.single.pitch!.midi, 60);
    // Nothing tells which key it is.
    expect(painterOf(tester).hinted, isEmpty);

    await tapKey(tester, 60);
    // The tap itself sounded through the lesson sounder.
    expect(h.audio.noteOns.map((n) => n.pitch), contains(60));
    // Validation flash, then the queue advances to the next note.
    await tester.pump(const Duration(milliseconds: 400));
    expect(staffOf(tester).elements.single.pitch!.midi, 62);
    expect(staffOf(tester).marks, isEmpty);

    await tapKey(tester, 62);
    await tester.pump(const Duration(milliseconds: 400));
    expect(staffOf(tester).marks, {0: StaffMark.right});
    await tester.pump(const Duration(milliseconds: 500));
    expect(h.done, [true]);
    // The success chime sounded (rising arpeggio on 84).
    expect(h.audio.noteOns.map((n) => n.pitch), containsAll([84, 88, 91]));
    await settle(tester);
  });

  testWidgets(
    'the second miss names the wrong key, shows the right one and costs '
    'flawless',
    (tester) async {
      final h = await pumpView(tester, block(['C4']));
      await tapKey(tester, 62); // wrong
      // One miss is not enough: the key is red for a moment, without a name.
      expect(painterOf(tester).wrong, {62});
      expect(painterOf(tester).labels, isEmpty);
      expect(find.textContaining('C’était'), findsNothing);

      await tapKey(tester, 64); // wrong again, same target
      expect(painterOf(tester).labels, {60: 'do', 64: 'mi'}); // fr → solfège
      expect(painterOf(tester).hinted, {60});
      expect(find.textContaining('C’était mi.'), findsOneWidget);
      expect(find.textContaining('Ici, c’est do'), findsOneWidget);
      // It stays until the next key.
      await tester.pump(const Duration(seconds: 2));
      expect(painterOf(tester).wrong, {64});

      await tapKey(tester, 60);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 500));
      expect(h.done, [false]);
      await settle(tester);
    },
  );

  testWidgets('melody mode enforces order without resetting progress', (
    tester,
  ) async {
    final h = await pumpView(
      tester,
      block(['C4', 'E4'], mode: ReadPlayMode.melody),
    );
    await tapKey(tester, 64); // out of order: judged wrong, no advance
    expect(staffOf(tester).marks, {0: StaffMark.current});

    await tapKey(tester, 60);
    expect(staffOf(tester).marks, {0: StaffMark.right, 1: StaffMark.current});
    await tapKey(tester, 64);
    await tester.pump(const Duration(milliseconds: 500));
    // The stray tap counted as a miss, but never undid the progress.
    expect(h.done, [false]);
    await settle(tester);
  });

  testWidgets('set mode completes in any order', (tester) async {
    final h = await pumpView(
      tester,
      block(['C4', 'E4', 'G4'], mode: ReadPlayMode.set),
    );
    expect(staffOf(tester).marks, isEmpty);
    await tapKey(tester, 67);
    expect(staffOf(tester).marks, {2: StaffMark.right});
    await tapKey(tester, 60);
    await tapKey(tester, 64);
    await tester.pump(const Duration(milliseconds: 500));
    expect(h.done, [true]);
    await settle(tester);
  });

  testWidgets('MIDI input advances but is not echoed by the sounder', (
    tester,
  ) async {
    final h = await pumpView(tester, block(['C4']));
    h.midi.emit(noteOnEvent(60));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 500));
    expect(h.done, [true]);
    // Only the chime sounded — the instrument itself already made the note.
    expect(h.audio.noteOns.map((n) => n.pitch).toSet(), {84, 88, 91});
    await settle(tester);
  });

  testWidgets('onCompleted fires exactly once, then input is ignored', (
    tester,
  ) async {
    final h = await pumpView(tester, block(['C4']));
    await tapKey(tester, 60);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 500));
    expect(h.done, [true]);

    final soundsAfter = h.audio.noteOns.length;
    await tapKey(tester, 60);
    h.midi.emit(noteOnEvent(60));
    await settle(tester);
    expect(h.done, [true]); // still exactly one call
    expect(h.audio.noteOns.length, soundsAfter); // done: taps no longer sound
  });

  testWidgets('the right name an octave away is another one', (tester) async {
    await pumpView(tester, block(['C4', 'E4']));
    await tapKey(tester, 62);
    await tapKey(tester, 48);
    expect(find.textContaining('C’était un autre do.'), findsOneWidget);
    await settle(tester);
  });

  testWidgets('a black key takes the spelling of the exercise', (tester) async {
    await pumpView(tester, block(['Bb4']));
    await tapKey(tester, 69);
    await tapKey(tester, 68);
    expect(painterOf(tester).labels[68], 'la♭');
    await settle(tester);
  });

  testWidgets('a chord tells which notes are still to find', (tester) async {
    await pumpView(tester, block(['C4', 'E4', 'G4'], mode: ReadPlayMode.set));
    await tapKey(tester, 60);
    await tapKey(tester, 62);
    await tapKey(tester, 65);
    expect(find.textContaining('C’était fa.'), findsOneWidget);
    expect(
      find.textContaining('Il reste à trouver : mi, sol.'),
      findsOneWidget,
    );
    await settle(tester);
  });

  testWidgets('the wrong key is named even where no help is given', (
    tester,
  ) async {
    await pumpView(tester, block(['C4'], labels: LessonLabelMode.never));
    await tapKey(tester, 62);
    await tapKey(tester, 62);
    expect(find.textContaining('C’était ré.'), findsOneWidget);
    expect(painterOf(tester).hinted, isEmpty);
    expect(painterOf(tester).labels, {62: 'ré'});
    await settle(tester);
  });

  test('every place of the staff has its words', () {
    expect(
      [
        for (final step in const [-4, -1, 0, 1, 7, 8, 9, 12])
          staffPlaceOf(step),
      ],
      [
        'below', 'justBelow', 'line1', 'space1', //
        'space4', 'line5', 'justAbove', 'above',
      ],
    );
  });
}
