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
import 'package:music/components/measure_overview.dart';
import 'package:music/state/performance_scoring_core.dart';
import 'package:music/state/run_review.dart';
import 'package:music/state/session_summary.dart';
import 'package:music/theme/redesign_theme.dart';
import 'package:music/widgets/run_texts.dart';

import '../support/localized.dart';
import '../support/run_fixtures.dart';

void main() {
  Future<RunTexts> texts(WidgetTester tester, String language) async {
    late RunTexts found;
    await tester.pumpWidget(
      ProviderScope(
        child: localizedApp(
          Builder(
            builder: (context) {
              found = RunTexts(context);
              return const SizedBox();
            },
          ),
          locale: Locale(language),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return found;
  }

  RunMistake drum(MistakeKind kind, {double reaction = 0}) => RunMistake(
    kind: kind,
    startMs: 0,
    slot: 0,
    measure: 0,
    waitMode: reaction > 0,
    expected: [
      NoteJudgment(
        noteIndex: 0,
        pitch: 36,
        startMs: 0,
        waitMode: reaction > 0,
        verdict: TimingVerdict.late,
        reactionMs: reaction > 0 ? reaction : null,
      ),
    ],
  );

  final piano = pianoRunWith(wrongPitch: 76);
  final kit = drumRun(DrumRun.passage);

  for (final (language, wrong, missedKick, slowKick, details, list) in [
    (
      'en',
      'E instead of D',
      'Kick missed',
      'Kick found in 0.8 s',
      '6 missed, one wrong and 3 late',
      'a, b and c',
    ),
    (
      'fr',
      'Mi à la place de ré',
      'Grosse caisse manquée',
      'Grosse caisse trouvée en 0,8 s',
      '6 manquées, une fausse et 3 en retard',
      'a, b et c',
    ),
    ('es', null, null, null, null, 'a, b y c'),
    ('it', null, null, null, null, 'a, b e c'),
  ]) {
    testWidgets('what happened, in $language', (tester) async {
      final t = await texts(tester, language);
      final mistake = piano.mistakes.firstWhere(
        (m) => m.kind == MistakeKind.wrong,
      );
      final said = [
        t.mistake(piano.score, mistake),
        t.mistake(kit.score, drum(MistakeKind.missed)),
        t.mistake(kit.score, drum(MistakeKind.late, reaction: 810)),
        t.details(piano.redoIn(piano.passage)),
      ];
      final wanted = [wrong, missedKick, slowKick, details];
      for (final (i, text) in said.indexed) {
        expect(text, isNotEmpty);
        if (wanted[i] case final exact?) expect(text, exact);
      }
      expect(t.list(['a', 'b', 'c']), list);
      expect(t.list(['a']), 'a');
      expect(t.list([]), '');
      expect(t.place(piano.score, mistake), contains('13'));
      expect({
        for (final b in [.25, .5, 1.0, 1.5]) t.beats(b),
      }, hasLength(4));
    });
  }

  testWidgets('altered notes are said, not drawn', (tester) async {
    final t = await texts(tester, 'fr');
    NoteJudgment at(int index) => NoteJudgment(
      noteIndex: index,
      pitch: piano.score.notes[index].pitch,
      startMs: piano.score.notes[index].startMs,
      waitMode: false,
      verdict: TimingVerdict.late,
    );
    final sharp = piano.score.notes.indexWhere((n) => n.pitch == 54);
    expect(t.noteName(piano.score, at(sharp)), 'Fa dièse');
    expect(t.noteName(piano.score, at(sharp), inside: true), 'fa dièse');
    // A note the score does not have.
    const extra = NoteJudgment(
      noteIndex: -1,
      pitch: 60,
      startMs: 0,
      waitMode: false,
      verdict: TimingVerdict.missed,
      wrong: true,
    );
    expect(t.keyName(piano.score, extra), 'do');
  });

  group('the numbers under the measures', () {
    List<String> texts(List<MeasureLabel> labels) => [
      for (final label in labels) label.text,
    ];

    test('the chosen pair, the ends, the hardest, then every eighth', () {
      final redo = List.filled(32, 0)
        ..[11] = 5
        ..[12] = 5
        ..[20] = 4
        ..[27] = 2;
      final labels = measureLabels(
        count: 32,
        redo: redo,
        unit: 28,
        selected: (11, 12),
      );
      expect(texts(labels), ['1', '8', '12–13', '21', '28', '32']);
      expect(labels.where((l) => l.strong), hasLength(3));
    });

    test('never on top of one another', () {
      final labels = measureLabels(
        count: 120,
        redo: List.filled(120, 3),
        unit: 7,
      );
      for (var i = 1; i < labels.length; i++) {
        expect(
          (labels[i].centre - labels[i - 1].centre) * 7,
          greaterThanOrEqualTo(26),
        );
      }
    });

    test('all of them under cells', () {
      final labels = measureLabels(
        count: 4,
        redo: [0, 1, 0, 0],
        unit: 90,
        every: true,
      );
      expect(texts(labels), ['1', '2', '3', '4']);
    });
  });

  group('MeasureOverview', () {
    late List<int> chosen;
    Future<void> show(
      WidgetTester tester, {
      bool anyMeasure = false,
      (int, int)? selected,
    }) {
      chosen = [];
      return tester.pumpWidget(
        localizedApp(
          ProviderScope(
            child: RedesignTheme(
              child: Center(
                child: SizedBox(
                  width: 400,
                  child: MeasureOverview(
                    notes: const [4, 4, 4, 4],
                    redo: const [0, 3, 0, 1],
                    selected: selected,
                    anyMeasure: anyMeasure,
                    semanticLabel: 'Measures',
                    onSelected: chosen.add,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('a tap near a measure to redo selects it', (tester) async {
      await show(tester);
      final box = tester.getRect(find.byType(MeasureOverview));
      await tester.tapAt(Offset(box.left + 150, box.top + 20));
      await tester.tapAt(Offset(box.left + 210, box.top + 20));
      expect(chosen, [1, 1]);
    });

    testWidgets('any measure answers when asked to', (tester) async {
      await show(tester, anyMeasure: true);
      final box = tester.getRect(find.byType(MeasureOverview));
      await tester.tapAt(Offset(box.left + 50, box.top + 20));
      expect(chosen, [0]);
    });

    testWidgets('a screen reader moves from one to the next', (tester) async {
      final handle = tester.ensureSemantics();
      await show(tester, selected: (1, 1));
      final node = tester.getSemantics(find.bySemanticsLabel('Measures'));
      expect(node.value, '2');
      expect(node.increasedValue, '4');
      tester.semantics.increase(find.semantics.byLabel('Measures'));
      expect(chosen, [3]);
      handle.dispose();
    });
  });
}
