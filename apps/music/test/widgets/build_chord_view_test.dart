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
import 'package:music/components/paper_actions.dart';
import 'package:music/courses/course_manifest.dart';
import 'package:music/courses/lesson_pitch.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/painters/lesson_keyboard_painter.dart';
import 'package:music/services/audio_service.dart';
import 'package:music/services/midi_service.dart';
import 'package:music/widgets/build_chord_view.dart';

import '../support/fakes.dart';
import '../support/lesson_driver.dart';

/// C major (C4-E4-G4 = 60-64-67).
BuildChordBlock block() =>
    CourseBlock.buildChord(
          notes: [
            for (final t in ['C4', 'E4', 'G4']) LessonPitch.parse(t)!,
          ],
          prompt: const {'fr': 'Construis do majeur'},
        )
        as BuildChordBlock;

void main() {
  late RecordingAudioService audio;
  late FakeMidiService midi;
  late List<bool> completions;

  Future<void> pump(WidgetTester tester) async {
    audio = RecordingAudioService();
    midi = FakeMidiService();
    addTearDown(midi.close);
    completions = [];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          audioServiceProvider.overrideWithValue(audio),
          midiServiceProvider.overrideWithValue(midi),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('fr'),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 700,
                child: BuildChordView(
                  block: block(),
                  onCompleted: ({required bool flawless}) =>
                      completions.add(flawless),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  LessonKeyboardPainter painter(WidgetTester tester) =>
      LessonDriver(tester).keyboard('buildchord-keyboard');

  Future<void> tapKey(WidgetTester tester, int pitch) =>
      LessonDriver(tester).press('buildchord-keyboard', pitch);

  /// Which notes of the chord are found, in order.
  List<bool> found(WidgetTester tester) => [
    for (final disc in tester.widgetList<FoundDisc>(find.byType(FoundDisc)))
      disc.found,
  ];

  List<int> noteOnPitches() => [for (final n in audio.noteOns) n.pitch];

  testWidgets('tapping a key sounds it and toggles the selection', (
    tester,
  ) async {
    await pump(tester);

    // The prompt and the chord's note names (fr solfège) are shown.
    expect(find.text('Construis do majeur'), findsOneWidget);
    for (final name in ['do', 'mi', 'sol']) {
      expect(find.text(name), findsOneWidget);
    }
    expect(found(tester), [false, false, false]);

    await tapKey(tester, 60);
    expect(noteOnPitches(), [60]);
    expect(painter(tester).selected, {60});
    expect(found(tester), [true, false, false]);

    // Tapping again toggles it off — and still sounds.
    await tapKey(tester, 60);
    expect(noteOnPitches(), [60, 60]);
    expect(painter(tester).selected, isEmpty);

    await tester.pump(const Duration(milliseconds: 350));
    expect(completions, isEmpty);
  });

  testWidgets('building the exact chord strums it and completes flawlessly', (
    tester,
  ) async {
    await pump(tester);

    await tapKey(tester, 60);
    await tapKey(tester, 64);
    await tapKey(tester, 67);

    expect(painter(tester).correct, {60, 64, 67});
    expect(found(tester), [true, true, true]);

    // The chord is strummed low-to-high after the three tap sounds.
    await tester.pump(const Duration(milliseconds: 250));
    expect(noteOnPitches().sublist(3), [60, 64, 67]);

    // Strum ends (~720 ms), then chime + 450 ms → onCompleted, exactly once.
    expect(completions, isEmpty);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(completions, [true]);
    await tester.pump(const Duration(seconds: 1));
    expect(completions, [true]);
  });

  testWidgets('a wrong full set strums, drops the strays, and a later fix '
      'completes without flawless', (tester) async {
    await pump(tester);

    await tapKey(tester, 60);
    await tapKey(tester, 64);
    await tapKey(tester, 65); // F4 — wrong

    // The wrong attempt keeps the selection, flashes only the stray key in
    // the ERROR colour, and never shows a success state.
    expect(painter(tester).selected, {60, 64, 65});
    expect(painter(tester).wrong, {65});
    expect(painter(tester).correct, isEmpty);
    // A first miss is not named.
    expect(find.textContaining('C’était'), findsNothing);

    // What was built is strummed, so the error is heard.
    await tester.pump(const Duration(milliseconds: 250));
    expect(noteOnPitches().sublist(3), [60, 64, 65]);

    // Flash over: the stray left with it, the right picks stayed — the
    // mistake never lingers looking pressed.
    await tester.pump(const Duration(milliseconds: 700));
    expect(painter(tester).wrong, isEmpty);
    expect(painter(tester).selected, {60, 64});

    // Add the right third → completes, but the miss cost flawless.
    await tapKey(tester, 67);
    await tester.pump(const Duration(milliseconds: 1300));
    expect(completions, [false]);
  });

  testWidgets(
    'a MIDI note is added without an app-synth tap, and never taken away',
    (tester) async {
      await pump(tester);

      // The instrument already sounds, so no synth tap is layered on top.
      // (Two pumps: one delivers the stream event, one renders the toggle.)
      midi.emit(noteOnEvent(60));
      await tester.pump();
      await tester.pump();
      expect(painter(tester).selected, {60});
      expect(audio.noteOns, isEmpty);

      midi.emit(noteOnEvent(60));
      await tester.pump();
      await tester.pump();
      expect(painter(tester).selected, {60});
      expect(audio.noteOns, isEmpty);
    },
  );

  testWidgets('after a wrong chord, the whole chord played again on the piano '
      'is right the first time', (tester) async {
    await pump(tester);
    Future<void> play(List<int> chord) async {
      for (final pitch in chord) {
        midi.emit(noteOnEvent(pitch));
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 1500));
    }

    await play([60, 64, 69]);
    expect(completions, isEmpty);
    expect(painter(tester).selected, {60, 64});

    await play([60, 64, 67]);
    expect(completions, [false]);
  });

  testWidgets('the second wrong chord names the stray key', (tester) async {
    await pump(tester);
    for (final pitch in [60, 64, 65]) {
      await tapKey(tester, pitch);
    }
    await tester.pump(const Duration(seconds: 1));
    await tapKey(tester, 69);
    await tester.pump(const Duration(seconds: 1));

    // It stays named, and red, until the next key.
    expect(find.textContaining('C’était la.'), findsOneWidget);
    expect(find.textContaining('Il reste à trouver : sol.'), findsOneWidget);
    expect(painter(tester).wrong, {69});
    expect(painter(tester).labels[69], 'la');
    await tapKey(tester, 67);
    expect(find.textContaining('C’était'), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    expect(completions, [false]);
  });
}
