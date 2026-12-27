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
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:music/state/usage_tracking_notifier.dart';
import 'package:music/components/opening_staff.dart';
import 'package:music/components/piece_card.dart';
import 'package:music/l10n/gen/app_localizations.dart';
import 'package:music/painters/opening_notes_painter.dart';
import 'package:music/services/score_preview_service.dart';
import 'package:music/services/sound_clip_player.dart';
import 'package:music/state/score_catalog.dart';
import 'package:music/state/session_notifier.dart';
import 'package:music/theme/cymbra_metrics.dart';
import 'package:music/theme/redesign_theme.dart';
import 'package:music/widgets/score_card.dart';

import '../support/localized.dart';
@GenerateNiceMocks([
  MockSpec<ScorePreviewService>(),
  MockSpec<SoundClipPlayer>(),
])
import 'entry_card_test.mocks.dart';

const _elise = CatalogEntry(
  id: 'catalog-elise',
  title: 'Lettre à Élise',
  composer: 'Ludwig van Beethoven',
  level: PracticeLevel.intermediate,
  catalogId: 'elise',
  instrument: ScoreInstrument.keyboard,
  tempoBpm: 72,
  timeSig: '3/8',
  hasPreview: true,
  openingNotes: '1 G2 0 3/8 E5/16 D#5/16 | E5/16 D#5/16 E5/16',
);

const _tablet = Size(1376, 1032);
const _phone = Size(956, 440);

void main() {
  late MockScorePreviewService previews;
  setUp(() => previews = MockScorePreviewService());

  Future<void> pump(
    WidgetTester tester,
    CatalogEntry entry, {
    Size size = _tablet,
    bool selected = false,
    VoidCallback? onPressed,
    double textScale = 1,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          scorePreviewServiceProvider.overrideWithValue(previews),
          soundClipPlayerProvider.overrideWithValue(MockSoundClipPlayer()),
          canUseOnlineServicesProvider.overrideWithValue(false),
          usageCollectionKillSwitchProvider.overrideWithValue(false),
        ],
        child: localizedApp(
          Builder(
            builder: (context) => Theme(
              data: redesignThemeData(Brightness.dark, context.metrics),
              child: MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(textScale)),
                child: Scaffold(
                  body: Align(
                    child: Builder(
                      builder: (context) => SizedBox(
                        width: context.metrics.compact ? 368 : 247,
                        height: PieceCard.heightOf(context),
                        child: EntryCard(
                          entry: entry,
                          selected: selected,
                          onPressed: onPressed ?? () {},
                          trailing: const Text('82 %'),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          locale: const Locale('fr'),
        ),
      ),
    );
    await tester.pump();
  }

  bool hasNotes(WidgetTester tester) => tester
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .map((p) => p.painter)
      .whereType<OpeningNotesPainter>()
      .single
      .opening
      .hasNotes;

  testWidgets('a tile shows the notes, the words and the extract button', (
    tester,
  ) async {
    await pump(tester, _elise);
    expect(hasNotes(tester), isTrue);
    expect(find.text('Lettre à Élise'), findsOneWidget);
    expect(find.text('Ludwig van Beethoven'), findsOneWidget);
    expect(find.text('Intermédiaire · Lent'), findsOneWidget);
    expect(find.text('82 %'), findsOneWidget);
    expect(find.byTooltip('Écouter un extrait de Lettre à Élise'), findsOne);
  });

  testWidgets(
    'a row on a phone has neither the tempo nor the button',
    (tester) async {
      await pump(tester, _elise, size: _phone);
      expect(find.text('Intermédiaire'), findsOneWidget);
      expect(find.byType(DiscButton), findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('the card is the plain one without readable notes', (
    tester,
  ) async {
    for (final text in [null, '2 G2 0 4/4 C5/4']) {
      await pump(
        tester,
        CatalogEntry(
          id: 'x',
          title: 'Menuet',
          composer: '',
          level: PracticeLevel.beginner,
          openingNotes: text,
        ),
      );
      expect(hasNotes(tester), isFalse);
      expect(find.text('Débutant'), findsOneWidget, reason: 'no tempo known');
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('is read aloud as one button, the staff left out', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pump(tester, _elise, selected: true);
    final node = tester.getSemantics(find.text('Lettre à Élise'));
    expect(
      node,
      isSemantics(
        label:
            'Lettre à Élise\nLudwig van Beethoven\n'
            'Intermédiaire · Lent\n82 %',
        isButton: true,
        isSelected: true,
        hasTapAction: true,
      ),
    );
    handle.dispose();
  });

  testWidgets('a tap opens the piece, the button plays its extract', (
    tester,
  ) async {
    var opened = 0;
    when(previews.fetchClip('elise')).thenAnswer((_) async => null);
    await pump(tester, _elise, onPressed: () => opened++);
    await tester.tap(find.text('Lettre à Élise'));
    expect(opened, 1);
    await tester.tap(find.byType(DiscButton));
    await tester.pumpAndSettle();
    verify(previews.fetchClip('elise')).called(1);
    expect(opened, 1);
    // The server has none after all: the button no longer answers.
    expect(
      tester.widget<DiscButton>(find.byType(DiscButton)).onPressed,
      isNull,
    );
  });

  testWidgets('no button without an extract', (tester) async {
    await pump(
      tester,
      const CatalogEntry(
        id: 'x',
        title: 'Menuet',
        composer: 'Petzold',
        level: PracticeLevel.advanced,
        catalogId: 'x',
      ),
    );
    expect(find.byType(DiscButton), findsNothing);
  });

  for (final (name, size) in [('tile', _tablet), ('row', _phone)]) {
    testWidgets('a $name holds larger text', (tester) async {
      await pump(tester, _elise, size: size, textScale: 1.3);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a staff alone names its piece, and follows a new one', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    Future<void> staff(String? notes) => tester.pumpWidget(
      localizedApp(
        SizedBox(
          width: 200,
          height: 100,
          child: OpeningStaff(
            openingNotes: notes,
            drums: false,
            title: 'Menuet',
          ),
        ),
        locale: const Locale('fr'),
      ),
    );
    await staff('1 G2 0 4/4 C5/4');
    expect(find.bySemanticsLabel('Premières notes : Menuet'), findsOne);
    await staff(null);
    expect(find.bySemanticsLabel('Portée vide : Menuet'), findsOne);
    handle.dispose();
  });

  test('the tempo word follows the bands of the filter', () async {
    final l10n = await AppLocalizations.delegate.load(const Locale('fr'));
    expect(tempoWord(l10n, null), isNull);
    expect([40, 75, 76, 120, 121].map((bpm) => tempoWord(l10n, bpm)), [
      'Lent',
      'Lent',
      'Modéré',
      'Modéré',
      'Rapide',
    ]);
  });
}
