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
import 'package:music/courses/lesson_rhythm.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/painters/rhythm_bar_painter.dart';
import 'package:music/services/audio_service.dart';
import 'package:music/services/midi_service.dart';
import 'package:music/state/note_label.dart' show NoteFigure;
import 'package:music/widgets/rhythm_tap_view.dart';

import '../support/fakes.dart';

const _q = RhythmFigure(NoteFigure.quarter);
const _qRest = RhythmFigure(NoteFigure.quarter, rest: true);

/// Two quarters in a 2/4 bar at 60 bpm: beat = 1000 ms, count-in = 2000 ms,
/// onsets at 0 and 1000, pattern end 2000 + 500 ms grace. Slow and short so a
/// widget test can pump through a whole pass in a sane wall time.
const _twoQuarters = RhythmTapBlock(
  pattern: [_q, _q],
  beats: 2,
  beatType: 4,
  bpm: 60,
  prompt: {'fr': 'Tape le rythme'},
);

RhythmBarPainter barOf(WidgetTester tester) =>
    tester.widget<CustomPaint>(find.byKey(const Key('rhythm-bar'))).painter!
        as RhythmBarPainter;

/// Ranks of the taps shown as missed.
Set<int> missedOf(WidgetTester tester) {
  final bar = barOf(tester);
  return {
    if (bar.judged)
      for (final (i, right) in bar.verdict.indexed)
        if (!right) i,
  };
}

void main() {
  Future<void> pumpView(
    WidgetTester tester, {
    required RecordingAudioService audio,
    required List<bool> completions,
    RhythmTapBlock block = _twoQuarters,
    FakeMidiService? midi,
  }) async {
    final fakeMidi = midi ?? FakeMidiService();
    addTearDown(fakeMidi.close);
    final container = ProviderContainer(
      overrides: [
        audioServiceProvider.overrideWithValue(audio),
        midiServiceProvider.overrideWithValue(fakeMidi),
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
            body: RhythmTapView(
              block: block,
              onCompleted: ({required bool flawless}) =>
                  completions.add(flawless),
            ),
          ),
        ),
      ),
    );
  }

  /// Advances the ticker in 100 ms frames ([ms] must be a multiple of 100).
  Future<void> advance(WidgetTester tester, int ms) async {
    for (var t = 0; t < ms; t += 100) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Taps Commencer and pumps through the one-bar count-in into tapping.
  Future<void> startIntoTapping(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('rhythm-start')));
    await tester.pump();
    await advance(tester, 2000);
    expect(find.byKey(const Key('rhythm-pad')), findsOneWidget);
  }

  testWidgets('draws every element of the pattern, including a rest', (
    tester,
  ) async {
    await pumpView(
      tester,
      audio: RecordingAudioService(),
      completions: [],
      block: const RhythmTapBlock(
        pattern: [_q, _qRest, _q],
        beats: 3,
        beatType: 4,
        bpm: 60,
        prompt: {'fr': 'Tape le rythme'},
      ),
    );
    expect(barOf(tester).pattern, const [_q, _qRest, _q]);
    expect(find.text('Tape le rythme'), findsOneWidget);
    expect(find.text('Écouter'), findsOneWidget);
    expect(find.text('Commencer'), findsOneWidget);
  });

  testWidgets('count-in fires one bar of clicks, first accented, then the '
      'pattern window follows on the same grid', (tester) async {
    final audio = RecordingAudioService();
    await pumpView(tester, audio: audio, completions: []);
    await tester.tap(find.byKey(const Key('rhythm-start')));
    await tester.pump();
    await advance(tester, 1900);
    // Exactly the bar's two count-in beats so far, downbeat accented.
    expect(audio.metronomeClicks, [true, false]);
    expect(find.byKey(const Key('rhythm-pad')), findsNothing);
    await advance(tester, 200);
    // The pattern window opened and its downbeat continued the same grid.
    expect(find.byKey(const Key('rhythm-pad')), findsOneWidget);
    expect(audio.metronomeClicks, [true, false, true]);
  });

  testWidgets('tapping on the onsets passes: chime, sounding pad taps and '
      'onCompleted(flawless: true) exactly once', (tester) async {
    final audio = RecordingAudioService();
    final completions = <bool>[];
    await pumpView(tester, audio: audio, completions: completions);
    await startIntoTapping(tester);

    await tester.tap(find.byKey(const Key('rhythm-pad'))); // onset 0
    await advance(tester, 1000);
    await tester.tap(find.byKey(const Key('rhythm-pad'))); // onset 1000
    // Each tap is heard: the pad sounds the fixed tap pitch.
    expect(audio.noteOns.where((n) => n.pitch == 76).length, 2);

    await advance(tester, 1500); // pattern end (2000) + half-beat grace (500)
    expect(find.text('Bravo !'), findsOneWidget);
    await advance(tester, 500); // success chime + the 450 ms completion delay
    expect(completions, [true]);
    // The chime's rising arpeggio was scheduled.
    expect(audio.noteOns.where((n) => n.pitch == 84).length, 1);
  });

  testWidgets('a first tap a little ahead of the beat counts, once', (
    tester,
  ) async {
    final completions = <bool>[];
    await pumpView(
      tester,
      audio: RecordingAudioService(),
      completions: completions,
    );
    await tester.tap(find.byKey(const Key('rhythm-start')));
    await tester.pump();
    await advance(tester, 900);
    // Counting along with the metronome is not playing the rhythm.
    await tester.tap(find.byKey(const Key('rhythm-count-in')));
    await advance(tester, 1000);
    // 100 ms ahead, the finger still down when the rhythm starts.
    final finger = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('rhythm-count-in'))),
    );
    await advance(tester, 200);
    await finger.up();
    await advance(tester, 900);
    await tester.tap(find.byKey(const Key('rhythm-pad')));
    await advance(tester, 2500);
    expect(completions, [true]);
  });

  testWidgets('tapping on the numbered beats counts as on the pad', (
    tester,
  ) async {
    final audio = RecordingAudioService();
    final completions = <bool>[];
    await pumpView(tester, audio: audio, completions: completions);
    final bar = find.byKey(const Key('rhythm-bar'));
    // Before the start, they do nothing.
    await tester.tap(bar);
    expect(audio.noteOns, isEmpty);
    await startIntoTapping(tester);
    await tester.tap(bar);
    await advance(tester, 1000);
    await tester.tap(bar);
    await advance(tester, 2000);
    expect(completions, [true]);
  });

  testWidgets('tapping steadily after each click passes', (tester) async {
    final completions = <bool>[];
    await pumpView(
      tester,
      audio: RecordingAudioService(),
      completions: completions,
    );
    await startIntoTapping(tester);
    await advance(tester, 300); // later than the 250 ms of a single tap
    await tester.tap(find.byKey(const Key('rhythm-pad')));
    await advance(tester, 1000);
    await tester.tap(find.byKey(const Key('rhythm-pad')));
    await advance(tester, 1700);
    expect(completions, [true]);
  });

  testWidgets('a pass out of time shows the missed taps, and retrying then '
      'tapping correctly completes with flawless: false', (tester) async {
    final audio = RecordingAudioService();
    final completions = <bool>[];
    await pumpView(tester, audio: audio, completions: completions);
    await startIntoTapping(tester);

    await advance(tester, 400); // 400 ms is outside the ±250 ms window
    await tester.tap(find.byKey(const Key('rhythm-pad')));
    await advance(tester, 2100); // to the end of the window
    expect(find.byKey(const Key('rhythm-retry')), findsOneWidget);
    expect(find.text('Bravo !'), findsNothing);
    expect(completions, isEmpty);

    expect(missedOf(tester), {0, 1});
    expect(find.text('Presque. 2 frappes sont à reprendre.'), findsOneWidget);

    // Trying again goes straight to the count-in.
    await tester.tap(find.byKey(const Key('rhythm-retry')));
    await tester.pump();
    expect(missedOf(tester), isEmpty);
    await advance(tester, 2000);
    await tester.tap(find.byKey(const Key('rhythm-pad')));
    await advance(tester, 1000);
    await tester.tap(find.byKey(const Key('rhythm-pad')));
    await advance(tester, 1500);
    await advance(tester, 500);
    // A perfect second pass still completes — but never as flawless.
    expect(completions, [false]);
  });

  testWidgets('Écouter plays the demo (taps + clicks) without completing', (
    tester,
  ) async {
    final audio = RecordingAudioService();
    final completions = <bool>[];
    await pumpView(tester, audio: audio, completions: completions);
    await tester.tap(find.byKey(const Key('rhythm-listen')));
    await tester.pump();
    await advance(tester, 500);
    expect(audio.noteOns.where((n) => n.pitch == 76).length, 1);
    expect(audio.metronomeClicks, isNotEmpty);
    await advance(tester, 2200); // demo runs out (2000 + half-beat tail)
    expect(audio.noteOns.where((n) => n.pitch == 76).length, 2);
    expect(completions, isEmpty);
    // Still on the intro: the exercise never armed.
    expect(find.byKey(const Key('rhythm-start')), findsOneWidget);
    expect(find.byKey(const Key('rhythm-pad')), findsNothing);
  });

  testWidgets('disposing mid-tapping stops the metronome and leaks nothing', (
    tester,
  ) async {
    final audio = RecordingAudioService();
    await pumpView(tester, audio: audio, completions: []);
    await startIntoTapping(tester);
    await tester.tap(find.byKey(const Key('rhythm-pad')));
    await advance(tester, 100);

    final clicksBefore = audio.metronomeClicks.length;
    final onsBefore = audio.noteOns.length;
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(milliseconds: 300));
    expect(audio.metronomeClicks.length, clicksBefore);
    expect(audio.noteOns.length, onsBefore);
  });

  testWidgets('a connected piano taps the rhythm on any key', (tester) async {
    final audio = RecordingAudioService();
    final completions = <bool>[];
    final midi = FakeMidiService();
    await pumpView(tester, audio: audio, completions: completions, midi: midi);
    await startIntoTapping(tester);

    // Play the two quarters from the instrument — any key counts as the pad.
    midi.emit(noteOnEvent(48));
    await advance(tester, 1000);
    midi.emit(noteOnEvent(52));
    await advance(tester, 2000); // grace, result, chime beat

    expect(completions, [true]);
    // The instrument already sounds: MIDI taps never trigger the synth tick
    // (the only noteOns are the completion chime's).
    expect(audio.noteOns.where((n) => n.pitch == 76), isEmpty);
  });

  testWidgets('tapping only while the bar is counted is told, and no note is '
      'to blame', (tester) async {
    await pumpView(tester, audio: RecordingAudioService(), completions: []);
    await tester.tap(find.byKey(const Key('rhythm-start')));
    await tester.pump();
    expect(
      find.text('Écoute le décompte. Tu tapes juste après le 1.'),
      findsOneWidget,
    );
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byKey(const Key('rhythm-count-in')));
      await advance(tester, 700);
    }
    await advance(tester, 3200);
    expect(find.text('Attends la fin du décompte, puis tape.'), findsOneWidget);
    expect(barOf(tester).judged, isFalse);

    // The next pass starts afresh: nothing tapped at all is another sentence.
    await tester.tap(find.byKey(const Key('rhythm-retry')));
    await tester.pump();
    await advance(tester, 4600);
    expect(find.text('Je n’ai entendu aucune frappe.'), findsOneWidget);
    expect(barOf(tester).judged, isFalse);
  });

  testWidgets('enough taps out of time are called uneven', (tester) async {
    await pumpView(tester, audio: RecordingAudioService(), completions: []);
    await startIntoTapping(tester);
    await advance(tester, 500);
    await tester.tap(find.byKey(const Key('rhythm-pad')));
    await tester.tap(find.byKey(const Key('rhythm-pad')));
    await advance(tester, 2100);
    expect(missedOf(tester), {0, 1});
    expect(
      find.text('Tes frappes ne sont pas assez régulières.'),
      findsOneWidget,
    );
  });

  testWidgets('a rhythm that starts with a rest does not say when to tap', (
    tester,
  ) async {
    await pumpView(
      tester,
      audio: RecordingAudioService(),
      completions: [],
      block: const RhythmTapBlock(
        pattern: [_qRest, _q],
        beats: 2,
        beatType: 4,
        bpm: 60,
        prompt: {'fr': 'Tape le rythme'},
      ),
    );
    await tester.tap(find.byKey(const Key('rhythm-start')));
    await tester.pump();
    expect(find.text('Écoute le décompte.'), findsOneWidget);
  });

  testWidgets('one missed tap is shown on the pattern and told', (
    tester,
  ) async {
    await pumpView(tester, audio: RecordingAudioService(), completions: []);
    await startIntoTapping(tester);
    await tester.tap(find.byKey(const Key('rhythm-pad'))); // the first only
    await advance(tester, 2600);
    expect(missedOf(tester), {1});
    expect(
      find.text('Presque. La deuxième frappe est à reprendre.'),
      findsOneWidget,
    );
  });

  testWidgets('taps in excess are told, and no note is to blame', (
    tester,
  ) async {
    final completions = <bool>[];
    await pumpView(
      tester,
      audio: RecordingAudioService(),
      completions: completions,
    );
    await startIntoTapping(tester);
    await tester.tap(find.byKey(const Key('rhythm-pad')));
    for (final wait in [300, 200, 200, 300]) {
      await advance(tester, wait);
      await tester.tap(find.byKey(const Key('rhythm-pad')));
    }
    await advance(tester, 1700);
    expect(missedOf(tester), isEmpty);
    expect(
      find.text('Presque. Il y a eu des frappes en trop.'),
      findsOneWidget,
    );
    expect(completions, isEmpty);
  });
}
