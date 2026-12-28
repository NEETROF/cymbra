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

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:music/screens/score_upload_screen.dart';
import 'package:music/services/audio_service.dart';
import 'package:music/services/catalog_service.dart';
import 'package:music/services/connectivity_service.dart';
import 'package:music/services/file_picker_service.dart';
import 'package:music/services/music_data_service.dart';
import 'package:music/services/notation_engine.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/services/private_soundfont_service.dart';
import 'package:music/services/score_upload_service.dart';
import 'package:music/services/soundfont_catalog_service.dart';
import 'package:music/services/soundfont_importer.dart';
import 'package:music/services/soundfont_source.dart';
import 'package:music/src/rust/api/musicxml.dart';
import 'package:music/state/app_theme_choice.dart';
import 'package:music/state/drums_access.dart';
import 'package:music/state/score_catalog.dart';

import 'fakes.dart';
import 'import_harness.mocks.dart';
import 'localized.dart';
import 'music_data_fakes.dart';
import 'notation_fakes.dart';
import 'prefs_fakes.dart';
import 'soundfont_fakes.dart';

export 'import_harness.mocks.dart';

/// The formats of the drawings, with the safe areas they assume.
enum ImportFormat {
  phone('mobile', Size(956, 440), TargetPlatform.iOS, 62, 0, 21),
  tablet('tablette', Size(1376, 1032), TargetPlatform.iOS, 0, 32, 20),
  desktop('ordinateur', Size(1440, 900), TargetPlatform.macOS, 0, 0, 0);

  const ImportFormat(
    this.drawing,
    this.size,
    this.platform,
    this.side,
    this.top,
    this.bottom,
  );

  final String drawing;
  final Size size;
  final TargetPlatform platform;
  final double side;
  final double top;
  final double bottom;

  void apply(WidgetTester tester) {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1
      ..padding = FakeViewPadding(
        left: side,
        right: side,
        top: top,
        bottom: bottom,
      );
    addTearDown(tester.view.reset);
  }
}

@GenerateNiceMocks([
  MockSpec<ScoreUploadService>(),
  MockSpec<FilePickerService>(),
  MockSpec<CatalogService>(),
])
class ImportHarness {
  ImportHarness({
    List<PickedScoreFile>? picks,
    NotationEngine? engine,
    bool drumsEnabled = false,
    AppThemeChoice theme = AppThemeChoice.dark,
  }) {
    when(picker.pickScores()).thenAnswer((_) async => picks ?? [file()]);
    when(upload.uploadAllowance()).thenAnswer(
      (_) async => const UploadAllowance(remaining: 9, max: 9, windowDays: 7),
    );
    accept();
    container = ProviderContainer(
      overrides: [
        filePickerProvider.overrideWithValue(picker),
        notationEngineProvider.overrideWithValue(engine ?? waltz()),
        scoreUploadServiceProvider.overrideWithValue(upload),
        catalogServiceProvider.overrideWithValue(MockCatalogService()),
        audioServiceProvider.overrideWithValue(audio),
        drumsEnabledProvider.overrideWithValue(drumsEnabled),
        // The preview installs the score's family font through the same
        // controller the player uses, so its seams must be doubled here.
        connectivityServiceProvider.overrideWithValue(const SteadyNetwork()),
        musicDataServiceProvider.overrideWithValue(FakeMusicDataService()),
        preferencesServiceProvider.overrideWithValue(FakePreferencesService()),
        soundFontSourceProvider.overrideWithValue(FakeSoundFontSource()),
        soundFontImporterProvider.overrideWithValue(FakeSoundFontImporter()),
        privateSoundFontServiceProvider.overrideWithValue(
          FakePrivateSoundFontService(),
        ),
        soundFontCatalogServiceProvider.overrideWithValue(
          FakeSoundFontCatalogService(),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.read(appThemeChoiceNotifierProvider.notifier).select(theme);
  }

  final picker = MockFilePickerService();
  final upload = MockScoreUploadService();
  final audio = RecordingAudioService();
  late final ProviderContainer container;

  static PickedScoreFile file([String name = 'valse-du-dimanche.mxl']) =>
      PickedScoreFile(name: name, bytes: Uint8List.fromList(const [1, 2, 3]));

  /// Every upload succeeds, except the file names of [failures].
  void accept({Map<String, Object> failures = const {}}) =>
      when(
        upload.upload(
          data: anyNamed('data'),
          filename: anyNamed('filename'),
          level: anyNamed('level'),
          rightsBasis: anyNamed('rightsBasis'),
          rightsAck: anyNamed('rightsAck'),
          fallbackTitle: anyNamed('fallbackTitle'),
          fallbackComposer: anyNamed('fallbackComposer'),
        ),
      ).thenAnswer((call) async {
        final failure = failures[call.namedArguments[#filename]];
        if (failure != null) throw failure;
        return ContributedScore(
          id: 'new-id',
          level: call.namedArguments[#level] as PracticeLevel,
          createdAt: DateTime.utc(2026),
          measureCount: 32,
          timeSig: '3/4',
          keyFifths: 0,
          title: 'Valse du dimanche',
        );
      });

  /// Opens the import from a page below it, as the catalogue does.
  Future<void> open(WidgetTester tester, {Locale? locale}) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: localizedApp(
          Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ScoreUploadScreen(),
                  ),
                ),
                child: const Text('open import'),
              ),
            ),
          ),
          locale: locale,
        ),
      ),
    );
    await tester.tap(find.text('open import'));
    await settle(tester);
  }

  /// The preview keeps a ticker, and a loading one never settles.
  static Future<void> settle(WidgetTester tester, [int frames = 12]) async {
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  static ScoreSummary summary({
    String? title = 'Valse du dimanche',
    String? composer = 'Camille Martin',
    int keyFifths = 0,
    InstrumentKind instrument = InstrumentKind.keyboard,
  }) => ScoreSummary(
    title: title,
    composer: composer,
    workKey: '',
    staves: 1,
    keyFifths: keyFifths,
    timeSig: '3/4',
    measureCount: 32,
    noteCount: 7,
    instrument: instrument,
  );

  /// The score of the drawings.
  static FakeNotationEngine waltz([ScoreSummary? said]) => FakeNotationEngine(
    document: _waltzDocument(),
    validateOutcome: ValidationOutcome(summary: said ?? summary()),
  );

  static FakeNotationEngine refusing(String code) =>
      FakeNotationEngine(validateOutcome: ValidationOutcome(rejectCode: code));
}

ScoreDocument _waltzDocument() {
  const time = TimeSignature(beats: 3, beatType: 4);
  const bars = [
    [('G', 4), ('B', 4), ('D', 5)],
    [('C', 5), ('A', 4), ('F', 4)],
    [('G', 4)],
  ];
  return ScoreDocument(
    tempoMap: [],
    instruments: const [],
    playOrder: const [],
    meta: const ScoreMeta(
      title: 'Valse du dimanche',
      composer: 'Camille Martin',
    ),
    staves: 1,
    attributes: const Attributes(
      divisions: 4,
      clefs: [Clef(staff: 1, sign: ClefSign.g, line: 2, positionDivisions: 0)],
      keyFifths: 0,
      time: time,
    ),
    measures: [
      for (final (i, bar) in bars.indexed)
        NotationMeasure(
          repeats: noRepeats,
          index: i,
          clefs: const [],
          keyFifths: 0,
          time: time,
          minWidth: 200,
          columns: const [],
          directions: const [],
          notes: [
            for (final (j, (step, octave)) in bar.indexed)
              noteEvent(
                positionDivisions: j * 4,
                pitch: Pitch(step: step, octave: octave, alter: 0),
                noteType: bar.length == 1 ? 'half' : 'quarter',
                dots: bar.length == 1 ? 1 : 0,
                durationDivisions: bar.length == 1 ? 12 : 4,
              ),
          ],
        ),
    ],
  );
}
