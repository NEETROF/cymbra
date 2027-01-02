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
import 'package:music/components/answer_tiles.dart';
import 'package:music/courses/course_manifest.dart';
import 'package:music/courses/lesson_pitch.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/services/audio_service.dart';
import 'package:music/widgets/lesson_staff.dart';
import 'package:music/widgets/name_note_view.dart';

import '../support/fakes.dart';

NameNoteBlock _block({List<String> notes = const ['C4']}) => NameNoteBlock(
  notes: [for (final n in notes) LessonPitch.parse(n)!],
  prompt: const {'fr': 'Nomme la note'},
);

/// How the answer at [index] shows.
AnswerTone tone(WidgetTester tester, int index) =>
    tester.widget<AnswerTiles>(find.byType(AnswerTiles)).answers[index].tone;

void main() {
  // Deterministic chip layout under the French locale (solfège names):
  // C4 target → [do, si, ré] (rotation 0); D4 at queue index 1 → [do, mi, ré]
  // (rotation 1, correct chip last).
  Future<({RecordingAudioService audio, List<bool> completions})> pumpView(
    WidgetTester tester,
    NameNoteBlock block,
  ) async {
    final audio = RecordingAudioService();
    final completions = <bool>[];
    final container = ProviderContainer(
      overrides: [audioServiceProvider.overrideWithValue(audio)],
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
            body: NameNoteView(
              block: block,
              onCompleted: ({required bool flawless}) =>
                  completions.add(flawless),
            ),
          ),
        ),
      ),
    );
    return (audio: audio, completions: completions);
  }

  testWidgets(
    'correct names advance the queue and complete flawless, with real '
    'French distractor names',
    (tester) async {
      final h = await pumpView(tester, _block(notes: const ['C4', 'D4']));

      // One note on the staff, localized chips.
      expect(find.byType(LessonStaff), findsOneWidget);
      expect(find.text('Nomme la note'), findsOneWidget);
      expect(find.text('do'), findsOneWidget);
      expect(find.text('si'), findsOneWidget);
      expect(find.text('ré'), findsOneWidget);

      // Name C4 correctly → the queue advances to D4 (new distractor set).
      await tester.tap(find.text('do'));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('mi'), findsOneWidget);
      expect(h.completions, isEmpty);

      // Name D4 correctly → completion beat (check icon), then the callback.
      await tester.tap(find.text('ré'));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      expect(h.completions, isEmpty); // the 450 ms beat is still running
      await tester.pump(const Duration(milliseconds: 500));
      expect(h.completions, [true]);
    },
  );

  testWidgets('every chip sounds its pitch on tap — browsing is ear training', (
    tester,
  ) async {
    final h = await pumpView(tester, _block());
    expect(h.audio.noteOns, isEmpty);

    // Wrong chips still sound: Si = B3 (59), Ré = D4 (62).
    await tester.tap(find.text('si'));
    expect(h.audio.noteOns.map((e) => e.pitch), contains(59));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('ré'));
    expect(h.audio.noteOns.map((e) => e.pitch), contains(62));
    await tester.pump(const Duration(milliseconds: 400));
    expect(h.audio.noteOns, hasLength(2));

    // The correct chip sounds too, and the earlier misses forfeit flawless.
    await tester.tap(find.text('do'));
    expect(h.audio.noteOns.map((e) => e.pitch), contains(60));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 500));
    expect(h.completions, [false]);
  });

  testWidgets('a note with a sign is never the only answer with one', (
    tester,
  ) async {
    for (final (note, others) in const [
      ('F#4', ['fa', 'sol♯']),
      ('C#4', ['do', 'ré♯']),
      ('G#4', ['sol', 'la♯']),
      ('Bb4', ['si', 'la♭']),
      ('Eb4', ['mi', 'ré♭']),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await pumpView(tester, _block(notes: [note]));
      final shown = [
        for (final answer
            in tester.widget<AnswerTiles>(find.byType(AnswerTiles)).answers)
          answer.label,
      ];
      expect(shown.skip(1), others, reason: note);
    }
  });

  testWidgets('a wrong chip flashes the error fill and never completes', (
    tester,
  ) async {
    final h = await pumpView(tester, _block());

    await tester.tap(find.text('ré')); // wrong: chip index 2
    await tester.pump(const Duration(milliseconds: 10));
    expect(tone(tester, 2), AnswerTone.wrong);
    // No success signal anywhere on a wrong answer.
    expect(find.byIcon(Icons.check_circle), findsNothing);
    expect(h.completions, isEmpty);

    // The flash is transient.
    await tester.pump(const Duration(milliseconds: 400));
    expect(tone(tester, 2), AnswerTone.neutral);
    expect(h.completions, isEmpty);
  });

  testWidgets('onCompleted fires exactly once', (tester) async {
    final h = await pumpView(tester, _block());

    await tester.tap(find.text('do'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 500));
    expect(h.completions, [true]);

    // Tapping again after completion only sounds — it never re-fires.
    await tester.tap(find.text('do'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 500));
    expect(h.completions, [true]);
  });
}
