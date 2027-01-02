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
import 'package:music/notation/music_signs.dart';
import 'package:music/services/audio_service.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/services/private_soundfont_service.dart';
import 'package:music/services/soundfont_catalog_service.dart';
import 'package:music/services/soundfont_importer.dart';
import 'package:music/services/soundfont_source.dart';
import 'package:music/state/piano_catalog.dart';
import 'package:music/state/score_font.dart';
import 'package:music/state/sign_player.dart';

import '../support/fakes.dart';
import '../support/prefs_fakes.dart';
import '../support/soundfont_fakes.dart';
import 'package:music/state/session_notifier.dart';
import '../support/session_fakes.dart';

void main() {
  late RecordingAudioService audio;
  late ProviderContainer container;
  late ProviderSubscription<SignPlayback> page;

  // Made inside each test, so that its timers follow the tester's clock.
  void open() {
    audio = RecordingAudioService();
    container = ProviderContainer(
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
      ],
    );
    addTearDown(container.dispose);
    page = container.listen(signPlayerProvider, (_, _) {});
  }

  SignPlayer player() => container.read(signPlayerProvider.notifier);

  // The tester only brings its clock: nothing is shown.
  testWidgets('plays the example, then rests', (tester) async {
    open();
    await player().play(MusicSign.sharp, percussion: false);
    expect(page.read(), SignPlayback.playing);

    await tester.pump(const Duration(seconds: 3));
    expect(audio.noteOns.map((note) => note.pitch), [65, 66]);
    expect(audio.noteOffs, [65, 66]);
    expect(page.read(), SignPlayback.rest);
  });

  testWidgets('another sign silences the one being heard', (tester) async {
    open();
    await player().play(MusicSign.whole, percussion: false);
    await tester.pump(const Duration(milliseconds: 100));
    expect(audio.noteOns, hasLength(1));
    expect(audio.noteOffs, isEmpty);

    await player().play(MusicSign.trebleClef, percussion: false);
    expect(audio.noteOffs, hasLength(1));
    await tester.pump(const Duration(seconds: 5));
    expect(audio.noteOns.map((note) => note.pitch), [69, 67]);
  });

  testWidgets('leaving the page stops the sound', (tester) async {
    open();
    await player().play(MusicSign.quarter, percussion: false);
    await tester.pump(const Duration(milliseconds: 100));
    page.close();
    await tester.pump(const Duration(milliseconds: 1));
    expect(audio.noteOffs, hasLength(1));
    await tester.pump(const Duration(seconds: 5));
    expect(audio.noteOns, hasLength(1));
  });

  testWidgets('the drums borrow the kit and give the piano back', (
    tester,
  ) async {
    open();
    await player().play(MusicSign.hiHatOpen, percussion: true);
    expect(container.read(scoreFontProvider), KitFontStatus.ready);
    await tester.pump(const Duration(seconds: 3));
    expect(audio.drumOns.map((stroke) => stroke.key), [42, 46]);
    expect(audio.noteOns, isEmpty);

    page.close();
    await tester.pump(const Duration(milliseconds: 1));
    expect(container.read(scoreFontProvider), KitFontStatus.inactive);
  });

  testWidgets('a kit already in use by a score stays in use', (tester) async {
    open();
    await container
        .read(scoreFontProvider.notifier)
        .setScoreFamily(percussion: true);
    await player().play(MusicSign.kick, percussion: true);
    await tester.pump(const Duration(seconds: 3));
    expect(audio.drumOns, isNotEmpty);

    page.close();
    await tester.pump(const Duration(milliseconds: 1));
    expect(container.read(scoreFontProvider), KitFontStatus.ready);
  });

  testWidgets('without a kit the drums stay silent', (tester) async {
    open();
    audio.awaitedLoadResult = false;
    await player().play(MusicSign.kick, percussion: true);
    await tester.pump(const Duration(seconds: 3));
    expect(audio.drumOns, isEmpty);
    expect(audio.noteOns, isEmpty);
    expect(page.read(), SignPlayback.unavailable);

    // Asked again, the kit is tried again.
    audio.awaitedLoadResult = true;
    await player().play(MusicSign.kick, percussion: true);
    await tester.pump(const Duration(seconds: 3));
    expect(audio.drumOns, isNotEmpty);
  });

  testWidgets('a piano sign after a drum sign waits for the piano', (
    tester,
  ) async {
    open();
    await player().play(MusicSign.kick, percussion: true);
    await tester.pump(const Duration(seconds: 3));

    final piano = audio.pendingAwaitedLoad = Completer();
    unawaited(player().play(MusicSign.sharp, percussion: false));
    await tester.pump(const Duration(seconds: 3));
    expect(container.read(scoreFontProvider), KitFontStatus.inactive);
    expect(audio.awaitedLoads.last, contains(defaultPianoId));
    expect(page.read(), SignPlayback.loading);
    expect(audio.noteOns, isEmpty);

    // Asked again meanwhile, it still waits.
    unawaited(player().play(MusicSign.sharp, percussion: false));
    await tester.pump(const Duration(seconds: 3));
    expect(audio.noteOns, isEmpty);

    piano.complete(true);
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    expect(audio.noteOns.map((note) => note.pitch), [65, 66]);
  });

  testWidgets('asked twice while the kit loads, the last sign is heard', (
    tester,
  ) async {
    open();
    audio.pendingAwaitedLoad = Completer();
    unawaited(player().play(MusicSign.kick, percussion: true));
    await tester.pump();
    unawaited(player().play(MusicSign.hiHatOpen, percussion: true));
    await tester.pump();
    expect(page.read(), SignPlayback.loading);

    audio.pendingAwaitedLoad!.complete(true);
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    expect(audio.awaitedLoads, hasLength(1));
    expect(audio.drumOns.map((stroke) => stroke.key), [42, 46]);
  });
}
