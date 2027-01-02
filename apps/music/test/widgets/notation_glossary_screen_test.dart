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
import 'package:flutter_test/flutter_test.dart';
import 'package:music/components/sign_card.dart';
import 'package:music/components/sign_detail.dart';
import 'package:music/notation/music_signs.dart';
import 'package:music/screens/notation_glossary_screen.dart';
import 'package:music/services/audio_service.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/services/private_soundfont_service.dart';
import 'package:music/services/soundfont_catalog_service.dart';
import 'package:music/services/soundfont_importer.dart';
import 'package:music/services/soundfont_source.dart';
import 'package:music/state/instrument_context.dart';
import 'package:music/state/sign_list.dart';
import 'package:music/theme/cymbra_tokens.dart';

import '../support/fakes.dart';
import '../support/localized.dart';
import '../support/prefs_fakes.dart';
import '../support/soundfont_fakes.dart';
import 'package:music/state/session_notifier.dart';
import '../support/session_fakes.dart';

const _tablet = Size(1176, 1032);
const _phone = Size(758, 440);

void main() {
  late RecordingAudioService audio;

  Future<ProviderContainer> open(
    WidgetTester tester, {
    Size size = _tablet,
    AppInstrument instrument = AppInstrument.keyboard,
    Locale locale = const Locale('fr'),
    double textScale = 1,
    Brightness brightness = Brightness.dark,
  }) async {
    audio = RecordingAudioService();
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher
      ..textScaleFactorTestValue = textScale
      ..platformBrightnessTestValue = brightness;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final container = ProviderContainer(
      overrides: [
        sessionNotifierProvider.overrideWith(FixedSession.new),
        audioServiceProvider.overrideWithValue(audio),
        preferencesServiceProvider.overrideWithValue(FakePreferencesService()),
        soundFontSourceProvider.overrideWithValue(FakeSoundFontSource()),
        soundFontImporterProvider.overrideWithValue(FakeSoundFontImporter()),
        privateSoundFontServiceProvider.overrideWithValue(
          FakePrivateSoundFontService(),
        ),
        soundFontCatalogServiceProvider.overrideWithValue(
          FakeSoundFontCatalogService(),
        ),
        effectiveInstrumentContextProvider.overrideWithValue(instrument),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: localizedApp(const NotationGlossaryScreen(), locale: locale),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  Finder card(MusicSign sign) =>
      find.byWidgetPredicate((w) => w is SignCard && w.sign == sign);
  Finder inDetail(String text) =>
      find.descendant(of: find.byType(SignDetail), matching: find.text(text));

  testWidgets('the piano starts with its notes, the first one explained', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('Lire la musique'), findsOneWidget);
    expect(find.text('Les notes'), findsOneWidget);
    expect(inDetail('Ronde'), findsOneWidget);
    expect(find.text('Où frapper'), findsNothing);
  });

  testWidgets('the drums have their own signs', (tester) async {
    await open(tester, instrument: AppInstrument.drums);
    expect(find.text('Lire la batterie'), findsOneWidget);
    // The theme and the heading over its signs.
    expect(find.text('Où frapper'), findsNWidgets(2));
    expect(inDetail('Grosse caisse'), findsOneWidget);
    expect(find.text('Dièses et bémols'), findsNothing);
  });

  testWidgets('a sign is explained beside the list, and played', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(card(MusicSign.sharp));
    await tester.pumpAndSettle();
    expect(inDetail('Dièse'), findsOneWidget);
    expect(find.textContaining('Il vaut jusqu’à la fin'), findsOneWidget);

    await tester.tap(find.text('Écouter fa, puis fa dièse'));
    await tester.pump(const Duration(seconds: 3));
    expect(audio.noteOns.map((note) => note.pitch), [65, 66]);
  });

  testWidgets('the button waits for the kit, and its absence is said', (
    tester,
  ) async {
    await open(tester, instrument: AppInstrument.drums);
    audio.pendingAwaitedLoad = Completer();
    await tester.tap(find.byKey(const Key('sign-listen')));
    await tester.pump();
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    audio.pendingAwaitedLoad!.complete(false);
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(
      find.text('Aucun aperçu disponible pour ce son pour l’instant.'),
      findsOneWidget,
    );
  });

  testWidgets('a theme lists its signs and explains the first', (tester) async {
    await open(tester);
    await tester.tap(find.text('Reprises'));
    await tester.pumpAndSettle();
    expect(inDetail('Début de reprise'), findsOneWidget);
    expect(card(MusicSign.whole), findsNothing);
    expect(card(MusicSign.repeatEnd), findsOneWidget);
  });

  testWidgets('a search explains its first sign, and can find nothing', (
    tester,
  ) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), 'bémol');
    await tester.pumpAndSettle();
    expect(card(MusicSign.flat), findsOneWidget);
    expect(card(MusicSign.whole), findsNothing);
    expect(inDetail('Ronde'), findsNothing);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(
      find.text('Aucun signe ne correspond à ta recherche.'),
      findsOneWidget,
    );
    expect(find.byType(SignCard), findsNothing);

    await tester.tap(find.text('Effacer la recherche'));
    await tester.pumpAndSettle();
    expect(card(MusicSign.whole), findsOneWidget);
    expect(find.text('zzz'), findsNothing);
  });

  testWidgets('on a phone the search opens from a button', (tester) async {
    await open(tester, size: _phone);
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.byKey(const Key('signs-search-open')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'soupir');
    await tester.pumpAndSettle();
    expect(card(MusicSign.restQuarter), findsOneWidget);

    await tester.tap(find.byTooltip('Effacer la recherche'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(card(MusicSign.whole), findsOneWidget);
  });

  testWidgets('it follows the light theme', (tester) async {
    await open(tester, brightness: Brightness.light);
    final context = tester.element(find.byType(SignDetail));
    expect(context.tokens.brightness, Brightness.light);
  });

  // Every sign is drawn in the list and in the detail, and nothing overflows.
  for (final locale in ['fr', 'en', 'es', 'it']) {
    for (final instrument in AppInstrument.values) {
      testWidgets('every sign fits, $locale, ${instrument.name}', (
        tester,
      ) async {
        for (final size in const [_tablet, _phone, Size(700, 620)]) {
          final container = await open(
            tester,
            size: size,
            instrument: instrument,
            locale: Locale(locale),
            textScale: 1.3,
          );
          final list = container.read(signListProvider.notifier);
          final percussion = instrument == AppInstrument.drums;
          for (final group in SignGroup.of(percussion: percussion)) {
            list.show(group);
            for (final sign in group.signs(percussion: percussion)) {
              list.select(sign);
              await tester.pump();
              expect(tester.takeException(), isNull, reason: '$size $sign');
            }
          }
          await tester.pumpWidget(const SizedBox());
          await tester.pumpAndSettle();
        }
      });
    }
  }
}
