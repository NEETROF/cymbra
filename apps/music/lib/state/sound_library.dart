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

import 'package:flutter/foundation.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/private_soundfont_service.dart';
import '../services/soundfont_importer.dart';
import 'imported_soundfonts.dart';
import 'piano_catalog.dart';
import 'sound_shelf.dart';

part 'sound_library.freezed.dart';
part 'sound_library.g.dart';

/// The file the player picked to add a sound.
@freezed
sealed class SoundPick with _$SoundPick {
  const factory SoundPick.accepted(PickedSoundFont file) = AcceptedSoundPick;

  /// Not a file the app reads.
  const factory SoundPick.refused(String? fileName) = RefusedSoundPick;
}

/// What the player must be told about a sound they added or proposed.
enum SoundLibraryCue {
  addFailed,

  /// Added, among the sounds of the instrument that is not shown.
  addedToDrums,
  addedToPiano,
  proposed,
  alreadyProposed,
  proposalFailed,
}

@freezed
abstract class SoundLibraryState with _$SoundLibraryState {
  const factory SoundLibraryState({
    /// The file waiting to be added, or null.
    SoundPick? pick,
    SoundLibraryCue? cue,

    /// Goes up with every [cue], so the same one twice is told twice.
    @Default(0) int cueSeq,
  }) = _SoundLibraryState;
}

/// Adding a sound and proposing it to everyone, from the Sounds screen
/// (change: restyle-music-app). It outlives the screen: a proposal on its way
/// ends well when the player leaves.
@Riverpod(keepAlive: true)
class SoundLibrary extends _$SoundLibrary {
  @override
  SoundLibraryState build() => const SoundLibraryState();

  /// Asks for a file. Giving up keeps the one picked before.
  Future<void> pickFile() async {
    try {
      final file = await ref.read(soundFontImporterProvider).pick();
      if (file == null) return;
      state = state.copyWith(pick: SoundPick.accepted(file));
    } on SoundFontImportException catch (e) {
      state = state.copyWith(pick: SoundPick.refused(e.fileName));
    } catch (e) {
      debugPrint('the sound file could not be picked: $e');
    }
  }

  void dropFile() => state = state.copyWith(pick: null);

  /// Adds the picked file under [name].
  Future<void> add(String name) async {
    final pick = state.pick;
    if (pick is! AcceptedSoundPick) return;
    dropFile();
    try {
      await ref
          .read(importedSoundFontsProvider.notifier)
          .addImport(pick.file.bytes, name, onAdded: _tellWhere);
    } catch (e) {
      debugPrint('the sound could not be added: $e');
      _tell(SoundLibraryCue.addFailed);
    }
  }

  /// The file itself says which instrument it is for: a sound of the other one
  /// is not on the screen the player added it from.
  void _tellWhere(PianoEntry entry) {
    if (ref.read(soundShelfProvider).mine.any((s) => s.id == entry.id)) return;
    _tell(switch (entry.family) {
      SoundFamily.percussion => SoundLibraryCue.addedToDrums,
      SoundFamily.keyboard => SoundLibraryCue.addedToPiano,
    });
  }

  /// Proposes the added sound [id] to everyone. The player has said that they
  /// may distribute it: the window does not send without it.
  Future<void> propose(
    String id, {
    required String licence,
    String author = '',
    String? whatChanged,
  }) async {
    try {
      await ref
          .read(importedSoundFontsProvider.notifier)
          .proposeToPublicCatalog(
            id,
            license: licence,
            attribution: author,
            attestation: true,
            resubmissionNote: whatChanged,
          );
      _tell(SoundLibraryCue.proposed);
    } on PrivateSoundFontException catch (e) {
      // 409: the same sound is already in the catalogue.
      _tell(
        e.statusCode == 409
            ? SoundLibraryCue.alreadyProposed
            : SoundLibraryCue.proposalFailed,
      );
    } catch (e) {
      debugPrint('the sound could not be proposed: $e');
      _tell(SoundLibraryCue.proposalFailed);
    }
  }

  void _tell(SoundLibraryCue cue) =>
      state = state.copyWith(cue: cue, cueSeq: state.cueSeq + 1);
}
