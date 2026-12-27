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

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/services/audio_service.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/services/private_soundfont_service.dart';
import 'package:music/services/soundfont_catalog_service.dart';
import 'package:music/services/soundfont_importer.dart';
import 'package:music/services/soundfont_source.dart';
import 'package:music/state/piano_catalog.dart';
import 'package:music/state/score_font.dart';
import 'package:music/state/selected_kit.dart';
import 'package:music/state/selected_piano.dart';

import '../support/fakes.dart';
import '../support/prefs_fakes.dart';
import '../support/soundfont_fakes.dart';

// The font-follows-score controller (change: add-drum-audio-channel): a
// percussion score installs the remembered kit through the AWAITED swap and
// publishes readiness; a keyboard return restores the remembered piano; every
// failure lands in the honest visual-only `unavailable` state.

PianoEntry _kit(String id) =>
    fakeDownloadPiano(id: id, label: id, family: SoundFamily.percussion);

ProviderContainer _container({
  required RecordingAudioService audio,
  FakePreferencesService? prefs,
  FakeSoundFontSource? source,
  List<PianoEntry> serverFonts = const [],

  /// Models a catalog carrying NO percussion font at all — the bundled kit
  /// ships today, so the degradation path has to be forced rather than
  /// inherited from a missing asset.
  bool withoutAnyKit = false,
}) {
  final container = ProviderContainer(
    overrides: [
      if (withoutAnyKit)
        pianoCatalogProvider.overrideWith(
          (ref) => builtInPianos, // keyboard fonts only
        ),
      preferencesServiceProvider.overrideWithValue(
        prefs ?? FakePreferencesService(),
      ),
      audioServiceProvider.overrideWithValue(audio),
      soundFontSourceProvider.overrideWithValue(
        source ?? FakeSoundFontSource(),
      ),
      soundFontImporterProvider.overrideWithValue(FakeSoundFontImporter()),
      privateSoundFontServiceProvider.overrideWithValue(
        FakePrivateSoundFontService(),
      ),
      soundFontCatalogServiceProvider.overrideWithValue(
        FakeSoundFontCatalogService(downloadable: serverFonts),
      ),
    ],
  );
  addTearDown(container.dispose);
  container.listen(scoreFontProvider, (_, _) {}, fireImmediately: true);
  container.listen(selectedKitProvider, (_, _) {}, fireImmediately: true);
  container.listen(selectedPianoProvider, (_, _) {}, fireImmediately: true);
  return container;
}

void main() {
  test(
    'a percussion score installs the remembered kit through the awaited swap '
    'and becomes ready',
    () async {
      final audio = RecordingAudioService();
      // The bundled-kit id resolvable (models the asset having landed, served
      // through the catalog like the bundled piano is).
      final c = _container(audio: audio, serverFonts: [_kit(defaultKitId)]);
      await pumpEventQueue();

      await c.read(scoreFontProvider.notifier).setScoreFamily(percussion: true);

      expect(c.read(scoreFontProvider), KitFontStatus.ready);
      expect(audio.awaitedLoads, ['/fake/soundfonts/$defaultKitId.sf2']);
      // The plain (unawaited) swap path was never used for the gate.
      expect(audio.loadedSoundFonts, isEmpty);
    },
  );

  test(
    'the bundled kit alone makes a percussion score ready to sound',
    () async {
      // The licence sign-off landed the asset: with nothing else configured, a
      // drum score resolves the bundled kit and opens the readiness gate.
      final audio = RecordingAudioService();
      final c = _container(audio: audio);
      await pumpEventQueue();

      await c.read(scoreFontProvider.notifier).setScoreFamily(percussion: true);

      expect(c.read(scoreFontProvider), KitFontStatus.ready);
      // The source seam resolves to a fake path, so the id is what this
      // layer can honestly assert; the real asset path is pinned by the
      // catalog/pubspec test in piano_catalog_test.dart.
      expect(audio.awaitedLoads.single, contains(defaultKitId));
    },
  );

  test('a failed awaited install lands in unavailable (visual-only)', () async {
    final audio = RecordingAudioService()..awaitedLoadResult = false;
    final c = _container(audio: audio, serverFonts: [_kit(defaultKitId)]);
    await pumpEventQueue();

    await c.read(scoreFontProvider.notifier).setScoreFamily(percussion: true);

    expect(c.read(scoreFontProvider), KitFontStatus.unavailable);
  });

  test('with no resolvable kit anywhere, the state is unavailable and nothing '
      'is swapped', () async {
    final audio = RecordingAudioService();
    final c = _container(audio: audio, withoutAnyKit: true);
    await pumpEventQueue();

    await c.read(scoreFontProvider.notifier).setScoreFamily(percussion: true);

    expect(c.read(scoreFontProvider), KitFontStatus.unavailable);
    expect(audio.awaitedLoads, isEmpty);
    expect(audio.loadedSoundFonts, isEmpty);
  });

  test('an unresolvable chosen kit falls back to the bundled kit', () async {
    final audio = RecordingAudioService();
    final prefs = FakePreferencesService({SelectedKit.prefsKey: 'broken-kit'});
    final c = _container(
      audio: audio,
      prefs: prefs,
      source: FakeSoundFontSource(failIds: {'broken-kit'}),
      serverFonts: [_kit('broken-kit'), _kit(defaultKitId)],
    );
    await pumpEventQueue();
    expect(c.read(selectedKitProvider), 'broken-kit');

    await c.read(scoreFontProvider.notifier).setScoreFamily(percussion: true);

    expect(c.read(scoreFontProvider), KitFontStatus.ready);
    expect(audio.awaitedLoads, ['/fake/soundfonts/$defaultKitId.sf2']);
  });

  test('returning to a keyboard surface restores the remembered piano and goes '
      'inactive', () async {
    final audio = RecordingAudioService();
    final c = _container(audio: audio, serverFonts: [_kit(defaultKitId)]);
    await pumpEventQueue();
    final notifier = c.read(scoreFontProvider.notifier);
    await notifier.setScoreFamily(percussion: true);
    expect(c.read(scoreFontProvider), KitFontStatus.ready);

    await notifier.setScoreFamily(percussion: false);

    expect(c.read(scoreFontProvider), KitFontStatus.inactive);
    // The piano came back through the existing resolve+load path (the
    // bundled default here).
    expect(audio.awaitedLoads.last, '/fake/soundfonts/$defaultPianoId.sf2');
  });

  test(
    'a keyboard score with no kit swap in between never reloads the piano',
    () async {
      final audio = RecordingAudioService();
      final c = _container(audio: audio);
      await pumpEventQueue();

      await c
          .read(scoreFontProvider.notifier)
          .setScoreFamily(percussion: false);

      expect(c.read(scoreFontProvider), KitFontStatus.inactive);
      expect(audio.loadedSoundFonts, isEmpty);
    },
  );

  test(
    'picking a different kit while a percussion score is active re-installs it',
    () async {
      final audio = RecordingAudioService();
      final c = _container(
        audio: audio,
        serverFonts: [_kit(defaultKitId), _kit('other-kit')],
      );
      await pumpEventQueue();
      final notifier = c.read(scoreFontProvider.notifier);
      await notifier.setScoreFamily(percussion: true);
      expect(audio.awaitedLoads, ['/fake/soundfonts/$defaultKitId.sf2']);

      // The picker writes the selection; this controller reacts via listen.
      await c.read(selectedKitProvider.notifier).select('other-kit');
      await pumpEventQueue();

      expect(c.read(scoreFontProvider), KitFontStatus.ready);
      expect(audio.awaitedLoads, [
        '/fake/soundfonts/$defaultKitId.sf2',
        '/fake/soundfonts/other-kit.sf2',
      ]);
    },
  );

  test('the piano asked back during a kit load comes last', () async {
    final audio = RecordingAudioService()..pendingAwaitedLoad = Completer();
    final c = _container(audio: audio);
    await pumpEventQueue();
    final notifier = c.read(scoreFontProvider.notifier);
    final kit = notifier.ensureKit();
    await pumpEventQueue();
    expect(audio.awaitedLoads, ['/fake/soundfonts/$defaultKitId.sf2']);

    final piano = notifier.setScoreFamily(percussion: false);
    await pumpEventQueue();
    // The piano waits for the kit: loaded together, either could end up last.
    expect(audio.awaitedLoads, hasLength(1));

    audio.pendingAwaitedLoad!.complete(true);
    await piano;
    expect(await kit, isFalse);
    expect(audio.awaitedLoads.last, '/fake/soundfonts/$defaultPianoId.sf2');
    expect(c.read(scoreFontProvider), KitFontStatus.inactive);
  });

  test('two calls for the kit share one load', () async {
    final audio = RecordingAudioService()..pendingAwaitedLoad = Completer();
    final c = _container(audio: audio);
    await pumpEventQueue();
    final notifier = c.read(scoreFontProvider.notifier);
    final first = notifier.ensureKit();
    await pumpEventQueue();
    final second = notifier.ensureKit();
    audio.pendingAwaitedLoad!.complete(true);
    expect(await Future.wait([first, second]), [true, true]);
    expect(audio.awaitedLoads, hasLength(1));
  });
}
