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

import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music/services/music_data_service.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/services/private_soundfont_service.dart';
import 'package:music/services/soundfont_importer.dart';
import 'package:music/services/soundfont_storage.dart';
import 'package:music/state/imported_soundfonts.dart';
import 'package:music/state/piano_catalog.dart';
import 'package:music/state/session_notifier.dart';

import '../support/music_data_fakes.dart';
import '../support/prefs_fakes.dart';
import '../support/soundfont_fakes.dart';

/// Private-library sync (change: add-soundfont-moderation): imports upload to the
/// server, propose/remove call through, and a build pulls the server library
/// down. Uses a real temp dir so the cache-to-file path runs.
void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('sf_sync_test');
  });
  tearDown(() async {
    if (tmp.existsSync()) await tmp.delete(recursive: true);
  });

  ProviderContainer container({
    required FakeSoundFontImporter importer,
    required FakePrivateSoundFontService private,
    FakePreferencesService? prefs,
    FakeMusicDataService? musicData,
  }) {
    final c = ProviderContainer(
      overrides: [
        preferencesServiceProvider.overrideWithValue(
          prefs ?? FakePreferencesService(),
        ),
        soundFontImporterProvider.overrideWithValue(importer),
        privateSoundFontServiceProvider.overrideWithValue(private),
        musicDataServiceProvider.overrideWithValue(
          musicData ?? FakeMusicDataService(),
        ),
        currentUserIdProvider.overrideWithValue('u1'),
        soundFontStorageDirProvider.overrideWith((ref) async => tmp),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  /// A real on-disk `.sf2` the importer "returns" (so the notifier can read its
  /// bytes to upload).
  Future<PianoEntry> realImport(String id, String label) async {
    final f = File('${tmp.path}/$id.sf2');
    await f.writeAsBytes('RIFF____sfbk$id'.codeUnits, flush: true);
    return PianoEntry(
      id: id,
      label: label,
      kind: PianoKind.user,
      source: f.path,
    );
  }

  test(
    'import uploads to the private library and records the remote id',
    () async {
      final entry = await realImport('u1', 'My Grand');
      final private = FakePrivateSoundFontService();
      final c = container(
        importer: FakeSoundFontImporter(next: entry),
        private: private,
      );
      await c.read(importedSoundFontsProvider.future);

      final imported = await c
          .read(importedSoundFontsProvider.notifier)
          .importSoundFont();

      expect(private.imported, ['My Grand']); // uploaded
      expect(imported?.remoteId, isNotNull); // server id recorded
      expect(
        c.read(importedSoundFontsProvider).requireValue.single.remoteId,
        imported?.remoteId,
      );
    },
  );

  test('sounds from before an erasure are forgotten, not sent', () async {
    final entry = await realImport('old', 'My Grand');
    final importer = FakeSoundFontImporter();
    final private = FakePrivateSoundFontService();
    final c = container(
      importer: importer,
      private: private,
      prefs: FakePreferencesService({
        ImportedSoundFonts.prefsKey: jsonEncode([entry.toJson()]),
      }),
      musicData: FakeMusicDataService(mark: 5000),
    );
    c.listen(importedSoundFontsProvider, (_, _) {});
    await pumpEventQueue(times: 50);
    expect(private.imported, isEmpty);
    expect(importer.deleted.map((e) => e.id), contains('old'));
    expect(c.read(importedSoundFontsProvider).requireValue, isEmpty);
  });

  test('without an answer about an erasure, a sound stays here', () async {
    final entry = await realImport('mine', 'My Grand');
    final private = FakePrivateSoundFontService();
    final c = container(
      importer: FakeSoundFontImporter(),
      private: private,
      prefs: FakePreferencesService({
        ImportedSoundFonts.prefsKey: jsonEncode([entry.toJson()]),
      }),
      musicData: FakeMusicDataService(error: Exception('offline')),
    );
    final kept = await c.read(importedSoundFontsProvider.future);
    expect(kept.map((e) => e.id), ['mine']);
    expect(private.imported, isEmpty);
  });

  test('proposeToPublicCatalog forwards licence + attestation', () async {
    final entry = await realImport('u1', 'My Grand');
    final private = FakePrivateSoundFontService();
    final c = container(
      importer: FakeSoundFontImporter(next: entry),
      private: private,
    );
    await c.read(importedSoundFontsProvider.future);
    final imported = await c
        .read(importedSoundFontsProvider.notifier)
        .importSoundFont();

    await c
        .read(importedSoundFontsProvider.notifier)
        .proposeToPublicCatalog(
          imported!.id,
          license: 'CC-BY-3.0',
          attribution: 'Me',
          attestation: true,
        );

    expect(private.proposed, hasLength(1));
    expect(private.proposed.single.license, 'CC-BY-3.0');
    expect(private.proposed.single.attestation, isTrue);
    expect(private.proposed.single.id, imported.remoteId);
  });

  test(
    'proposing an un-synced font throws instead of a silent no-op',
    () async {
      // A local-only entry (import upload failed): no remote id yet.
      final entry = await realImport('u1', 'My Grand');
      final private = FakePrivateSoundFontService()..failImport = true;
      final c = container(
        importer: FakeSoundFontImporter(next: entry),
        private: private,
      );
      await c.read(importedSoundFontsProvider.future);
      final imported = await c
          .read(importedSoundFontsProvider.notifier)
          .importSoundFont();
      expect(imported?.remoteId, isNull);

      expect(
        () => c
            .read(importedSoundFontsProvider.notifier)
            .proposeToPublicCatalog(
              imported!.id,
              license: 'x',
              attestation: true,
            ),
        throwsA(isA<PrivateSoundFontException>()),
      );
    },
  );

  test('remove deletes the font server-side so it stops syncing', () async {
    final entry = await realImport('u1', 'My Grand');
    final private = FakePrivateSoundFontService();
    final c = container(
      importer: FakeSoundFontImporter(next: entry),
      private: private,
    );
    await c.read(importedSoundFontsProvider.future);
    final imported = await c
        .read(importedSoundFontsProvider.notifier)
        .importSoundFont();

    await c.read(importedSoundFontsProvider.notifier).remove(imported!.id);

    expect(private.deleted, [imported.remoteId]);
    expect(c.read(importedSoundFontsProvider).requireValue, isEmpty);
  });

  test(
    'build pulls a server-only font into the registry (cross-device sync)',
    () async {
      // The server library already has a font this device never imported — and it
      // was already proposed (accepted). Changing device must recover both.
      final private = FakePrivateSoundFontService(
        library: const [
          RemoteSoundFont(
            id: 'remote-x',
            label: 'Shared Grand',
            sizeBytes: 12,
            proposalStatus: 'accepted',
          ),
        ],
      );
      final c = container(importer: FakeSoundFontImporter(), private: private);

      final synced = await c.read(importedSoundFontsProvider.future);

      // It appears as a user piano backed by a downloaded cache file, carrying the
      // server's proposal status so the tag shows on the new device too.
      final font = synced.singleWhere((e) => e.remoteId == 'remote-x');
      expect(font.label, 'Shared Grand');
      expect(font.kind, PianoKind.user);
      expect(File(font.source).existsSync(), isTrue);
      expect(font.proposalStatus, 'accepted');
    },
  );

  test(
    'refresh upgrades a proposal status after a moderation decision',
    () async {
      // The device holds a font whose proposal is pending.
      final private = FakePrivateSoundFontService(
        library: const [
          RemoteSoundFont(
            id: 'remote-u1',
            label: 'My Grand',
            sizeBytes: 1,
            proposalStatus: 'pending',
          ),
        ],
      );
      final c = container(importer: FakeSoundFontImporter(), private: private);
      await c.read(importedSoundFontsProvider.future);
      expect(
        c.read(importedSoundFontsProvider).requireValue.single.proposalStatus,
        'pending',
      );

      // A moderator accepts it in the back office; the app re-syncs on hub open.
      private.library
        ..clear()
        ..add(
          const RemoteSoundFont(
            id: 'remote-u1',
            label: 'My Grand',
            sizeBytes: 1,
            proposalStatus: 'accepted',
          ),
        );
      await c.read(importedSoundFontsProvider.notifier).refresh();

      expect(
        c.read(importedSoundFontsProvider).requireValue.single.proposalStatus,
        'accepted',
      );
    },
  );
}
