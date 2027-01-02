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
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/components/buttons.dart';
import 'package:music/components/cards.dart';
import 'package:music/components/chips.dart';
import 'package:music/components/choice_menu.dart';
import 'package:music/components/edge_panel.dart';
import 'package:music/components/labelled_field.dart';
import 'package:music/components/message_dialog.dart';
import 'package:music/components/piece_panel.dart';
import 'package:music/components/ranking.dart';
import 'package:music/components/score_bar.dart';
import 'package:music/components/segmented_tabs.dart';
import 'package:music/components/setting_controls.dart';
import 'package:music/components/state_panels.dart';
import 'package:music/components/whole_line.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/painters/podium_painter.dart';
import 'package:music/theme/cymbra_metrics.dart';
import 'package:music/theme/cymbra_tokens.dart';
import 'package:music/theme/cymbra_type.dart';
import 'package:music/theme/redesign_theme.dart';

import 'component_catalogue.dart';

void main() {
  Future<void> show(
    WidgetTester tester,
    Widget child, {
    Size size = const Size(1440, 900),
    double textScale = 1,
    Brightness brightness = Brightness.dark,
  }) {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    return tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: redesignThemeData(
          brightness,
          size.shortestSide < 600 ? CymbraMetrics.phone : CymbraMetrics.large,
        ),
        locale: const Locale('fr'),
        home: MediaQuery(
          data: MediaQueryData(
            size: size,
            textScaler: TextScaler.linear(textScale),
          ),
          child: Material(child: child),
        ),
      ),
    );
  }

  // The catalogue holds every component in its states: laying it out checks
  // that none overflows, whatever the format, the theme and the text size.
  for (final brightness in Brightness.values) {
    for (final size in const [Size(956, 440), Size(1376, 1032)]) {
      for (final textScale in const [1.0, 1.3]) {
        testWidgets(
          'nothing overflows: ${brightness.name}, $size, text $textScale',
          (tester) async {
            await show(
              tester,
              const ComponentCatalogue(),
              size: size,
              textScale: textScale,
              brightness: brightness,
            );
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }

  testWidgets('every control is at least 44 points high', (tester) async {
    await show(tester, const ComponentCatalogue(), size: const Size(956, 440));
    for (final type in [FilledButton, OutlinedButton, FilterPill, OptionChip]) {
      for (final element in find.byType(type).evaluate()) {
        expect(element.size!.height, greaterThanOrEqualTo(44), reason: '$type');
      }
    }
  });

  testWidgets('a field keeps its height in the dense theme of a computer', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await show(
      tester,
      Builder(
        builder: (context) => Theme(
          data: Theme.of(
            context,
          ).copyWith(visualDensity: VisualDensity.compact),
          child: Center(
            child: LabelledField(label: 'E-mail', controller: controller),
          ),
        ),
      ),
    );
    final text = tester.getRect(find.byType(EditableText));
    final field = tester.getRect(find.byType(TextField));
    expect(field.height, 58);
    // The frame fills it: the text is in the middle, not above it.
    expect(text.center.dy, moreOrLessEquals(field.center.dy, epsilon: .5));
  });

  testWidgets('SegmentedTabs tells which one is taken', (tester) async {
    final semantics = tester.ensureSemantics();
    final taken = <String>[];
    await show(
      tester,
      Center(
        child: SegmentedTabs(
          values: const ['a', 'b'],
          selected: 'a',
          labelOf: (value) => 'Tab $value',
          onSelected: taken.add,
        ),
      ),
    );
    expect(
      tester.getSemantics(find.text('Tab a')),
      isSemantics(isSelected: true),
    );
    await tester.tap(find.text('Tab b'));
    expect(taken, ['b']);
    semantics.dispose();
  });

  testWidgets('a pill and a chip answer, and say when they are on', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var taps = 0;
    await show(
      tester,
      Column(
        children: [
          FilterPill(label: 'Pill', selected: true, onPressed: () => taps++),
          OptionChip(label: 'Chip', selected: false, onPressed: () => taps++),
        ],
      ),
    );
    await tester.tap(find.text('Pill'));
    await tester.tap(find.text('Chip'));
    expect(taps, 2);
    expect(
      tester.getSemantics(find.text('Pill')),
      isSemantics(isSelected: true),
    );
    semantics.dispose();
  });

  testWidgets('ScoreBar reads its value aloud', (tester) async {
    final semantics = tester.ensureSemantics();
    Widget bar(double value) => Center(
      child: ScoreBar(value: value, semanticLabel: 'Best score 45 %'),
    );
    await show(tester, bar(.45));
    expect(find.bySemanticsLabel('Best score 45 %'), findsOneWidget);
    await show(tester, bar(.95));
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('what lies on paper takes the colours of the paper', (
    tester,
  ) async {
    late CymbraTokens seen;
    await show(
      tester,
      PaperSurface(
        child: Builder(
          builder: (context) {
            seen = context.tokens;
            return const SizedBox();
          },
        ),
      ),
    );
    final paper = CymbraTokens.dark.onPaper;
    expect(seen.background, paper.background);
    expect(seen.text, paper.text);
    expect(seen.accent, paper.accent);
  });

  testWidgets('a dialog returns the answer', (tester) async {
    bool? answer;
    await show(
      tester,
      Builder(
        builder: (context) => FilledButton(
          onPressed: () async => answer = await showCymbraDialog<bool>(
            context,
            builder: (context) => MessageDialog(
              title: 'Delete?',
              text: 'For good.',
              actions: [
                DangerButton(
                  label: 'Delete',
                  onPressed: () => Navigator.pop(context, true),
                ),
              ],
            ),
          ),
          child: const Text('Open'),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('For good.'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(answer, isTrue);
  });

  testWidgets('a notice without an action has no button', (tester) async {
    await show(
      tester,
      const NoticeBanner(title: 'a', text: 'b', icon: Icons.cloud_off),
    );
    expect(find.byType(ButtonStyleButton), findsNothing);
  });

  testWidgets('ChoiceMenu opens under its pill, and tells the choice', (
    tester,
  ) async {
    final taken = <int>[];
    await show(
      tester,
      Align(
        alignment: Alignment.topRight,
        child: ChoiceMenu(
          semanticLabel: 'Pick',
          selected: 0,
          onSelected: taken.add,
          choices: const [
            (value: 0, label: 'Now', detail: '9 days left'),
            (value: 1, label: 'Before', detail: null),
          ],
        ),
      ),
    );
    await tester.tap(find.text('Now'));
    await tester.pumpAndSettle();
    expect(find.text('9 days left'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Before')).dx,
      greaterThanOrEqualTo(1440 - 300),
    );
    await tester.tap(find.text('Before'));
    await tester.pumpAndSettle();
    expect(taken, [1]);
    expect(find.text('Before'), findsNothing);
  });

  testWidgets('the podium leaves a place nobody holds without a note', (
    tester,
  ) async {
    await show(
      tester,
      const Center(
        child: SizedBox(
          width: 460,
          height: 380,
          child: Podium(
            semanticLabel: 'Top three',
            places: [
              (
                rank: '1st',
                name: 'Ada',
                value: '9 pts',
                onTap: null,
                tapHint: null,
              ),
            ],
          ),
        ),
      ),
    );
    final painter = tester
        .widgetList<CustomPaint>(
          find.descendant(
            of: find.byType(Podium),
            matching: find.byType(CustomPaint),
          ),
        )
        .map((paint) => paint.painter)
        .whereType<PodiumPainter>()
        .single;
    expect(painter.count, 1);
    expect(painter.shouldRepaint(painter), isFalse);
    expect(tester.takeException(), isNull);
  });

  bool whole(WidgetTester tester, String text) {
    final paragraph = tester.renderObject<RenderParagraph>(
      find.descendant(of: find.text(text), matching: find.byType(RichText)),
    );
    return !paragraph.didExceedMaxLines &&
        paragraph.getMinIntrinsicWidth(double.infinity) <=
            paragraph.size.width + .5;
  }

  for (final locale in AppLocalizations.supportedLocales) {
    final l10n = lookupAppLocalizations(locale);
    for (final (size, width) in const [
      (Size(956, 440), 330.0),
      (Size(1376, 1032), 340.0),
    ]) {
      for (final textScale in const [1.0, 1.3]) {
        final on = '${locale.languageCode}, $size, text $textScale';

        testWidgets('the actions on a piece are whole words: $on', (t) async {
          final labels = [
            l10n.catalogueFile,
            l10n.leaderboardTitle,
            l10n.reportAction,
          ];
          await show(
            t,
            Center(
              child: SizedBox(
                width: width,
                child: PiecePanel(
                  openingNotes: null,
                  drums: false,
                  title: 'Arabesque',
                  subtitle: 'Claude Debussy',
                  facts: const [],
                  main: FilledButton(onPressed: () {}, child: const Text('▶')),
                  links: [
                    for (final label in labels)
                      QuietLink(
                        icon: Icons.outlined_flag,
                        label: label,
                        onPressed: () {},
                      ),
                  ],
                ),
              ),
            ),
            size: size,
            textScale: textScale,
          );
          for (final label in labels) {
            expect(whole(t, label), isTrue, reason: label);
          }
        });

        testWidgets('a setting has its whole name: $on', (t) async {
          await show(
            t,
            Center(
              child: SizedBox(
                width: width,
                child: Column(
                  children: [
                    EdgePanelTitle(title: l10n.playSettingsFirstTitle),
                    SettingSlider(
                      title: l10n.playSpeedTitle,
                      valueText: '100 %',
                      detail: l10n.playSpeedBeats(120),
                      value: 1,
                      min: .25,
                      max: 2,
                      divisions: 35,
                      onChanged: (_) {},
                      startLabel: '25 %',
                      endLabel: '200 %',
                    ),
                  ],
                ),
              ),
            ),
            size: size,
            textScale: textScale,
          );
          expect(whole(t, l10n.playSettingsFirstTitle), isTrue);
          expect(whole(t, l10n.playSpeedTitle), isTrue);
        });
      }
    }
  }

  testWidgets('a line without the room is smaller, never cut', (tester) async {
    await show(
      tester,
      Builder(
        builder: (context) => Center(
          child: SizedBox(
            width: 90,
            child: WholeLine(
              '48 ms d’avance',
              style: context.type.text(TextSize.s16),
            ),
          ),
        ),
      ),
      textScale: 1.3,
    );
    final line = find.text('48 ms d’avance');
    expect(
      tester.renderObject<RenderParagraph>(line).didExceedMaxLines,
      isFalse,
    );
    expect(tester.getSize(line).width, greaterThan(90));
    expect(tester.getRect(line).width, lessThanOrEqualTo(90.01));
  });
}
