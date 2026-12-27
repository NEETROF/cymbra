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

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:music/services/private_soundfont_service.dart';
import 'package:music/services/soundfont_importer.dart';
import 'package:music/state/imported_soundfonts.dart';
import 'package:music/state/sound_library.dart';

import '../support/sounds_scene.dart';
@GenerateNiceMocks([
  MockSpec<PrivateSoundFontService>(),
  MockSpec<SoundFontImporter>(),
])
import 'sound_library_test.mocks.dart';

final _file = PickedSoundFont(
  bytes: Uint8List.fromList('RIFF____sfbk'.codeUnits),
  suggestedLabel: 'Salon',
);

void main() {
  late MockSoundFontImporter importer;
  late MockPrivateSoundFontService server;
  late ProviderContainer c;

  setUp(() async {
    importer = MockSoundFontImporter();
    server = MockPrivateSoundFontService();
    c = ProviderContainer(
      overrides: [
        ...SoundsScene(added: [addedSound('x', 'X')]).overrides,
        soundFontImporterProvider.overrideWithValue(importer),
        privateSoundFontServiceProvider.overrideWithValue(server),
      ],
    );
    addTearDown(c.dispose);
    await c.read(importedSoundFontsProvider.future);
  });

  SoundLibrary notifier() => c.read(soundLibraryProvider.notifier);
  SoundLibraryState state() => c.read(soundLibraryProvider);

  test('a picked file waits to be named; giving up keeps it', () async {
    when(importer.pick()).thenAnswer((_) async => _file);
    await notifier().pickFile();
    expect((state().pick! as AcceptedSoundPick).file.fileName, 'Salon.sf2');
    when(importer.pick()).thenAnswer((_) async => null);
    await notifier().pickFile();
    expect(state().pick, isA<AcceptedSoundPick>());
    notifier().dropFile();
    expect(state().pick, isNull);
  });

  test('a refused file is named; another trouble changes nothing', () async {
    when(importer.pick()).thenThrow(const SoundFontImportException('a.sf3'));
    await notifier().pickFile();
    expect((state().pick! as RefusedSoundPick).fileName, 'a.sf3');
    await notifier().add('Name');
    verifyNever(importer.save(any, any));

    notifier().dropFile();
    when(importer.pick()).thenThrow(StateError('no picker'));
    await notifier().pickFile();
    expect(state().pick, isNull);
  });

  test('a sound that cannot be kept is told', () async {
    when(importer.pick()).thenAnswer((_) async => _file);
    when(importer.save(any, any)).thenThrow(StateError('disk full'));
    await notifier().pickFile();
    await notifier().add('Salon');
    expect(state().pick, isNull);
    expect(state().cue, SoundLibraryCue.addFailed);
  });

  test('a proposal is told whatever its end', () async {
    Future<SoundLibraryCue?> end([Object? error]) async {
      final call = when(
        server.propose(
          any,
          license: anyNamed('license'),
          attribution: anyNamed('attribution'),
          attestation: anyNamed('attestation'),
          resubmissionNote: anyNamed('resubmissionNote'),
        ),
      );
      error == null ? call.thenAnswer((_) async {}) : call.thenThrow(error);
      await notifier().propose('x', licence: 'CC-BY 4.0', author: 'Camille');
      return state().cue;
    }

    expect(
      await end(const PrivateSoundFontException('same', statusCode: 409)),
      SoundLibraryCue.alreadyProposed,
    );
    expect(
      await end(const PrivateSoundFontException('no', statusCode: 500)),
      SoundLibraryCue.proposalFailed,
    );
    expect(await end(StateError('offline')), SoundLibraryCue.proposalFailed);
    expect(await end(), SoundLibraryCue.proposed);
    expect(state().cueSeq, 4);
    verify(
      server.propose(
        'remote-x',
        license: 'CC-BY 4.0',
        attribution: 'Camille',
        attestation: true,
        resubmissionNote: null,
      ),
    ).called(4);
  });
}
