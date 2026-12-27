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

import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/preferences_service.dart';
import 'player_preferences.dart';

part 'player_setup.freezed.dart';
part 'player_setup.g.dart';

/// Which instruments the player has been through the play settings for (change:
/// open-music-pieces-directly). The settings show by themselves once for each,
/// on this device; every later piece opens on the player.
@freezed
abstract class PlayerSetup with _$PlayerSetup {
  const PlayerSetup._();

  const factory PlayerSetup({
    /// False until the stored answers arrive: the screen decides nothing before.
    @Default(false) bool loaded,
    @Default(false) bool piano,
    @Default(false) bool drums,
  }) = _PlayerSetup;

  bool isDone({required bool percussion}) => percussion ? drums : piano;
}

@Riverpod(keepAlive: true)
class PlayerSetupNotifier extends _$PlayerSetupNotifier {
  static const String pianoKey = 'player_setup_piano';
  static const String drumsKey = 'player_setup_drums';

  @override
  PlayerSetup build() {
    unawaited(_restore());
    return const PlayerSetup();
  }

  Future<void> _restore() async {
    final prefs = ref.read(preferencesServiceProvider);
    try {
      final stored = await prefs.getString(pianoKey);
      // A record of play settings from an earlier version means the piano
      // settings have been seen. Answered once and stored: this version writes
      // that same record as soon as a setting changes.
      final piano = stored == null
          ? await prefs.getString(PlayerPreferences.prefsKey) != null
          : stored == 'true';
      if (stored == null) await prefs.setString(pianoKey, '$piano');
      final drums = await prefs.getString(drumsKey) == 'true';
      state = PlayerSetup(
        loaded: true,
        piano: state.piano || piano,
        drums: state.drums || drums,
      );
    } catch (_) {
      // Storage unavailable: asking again on every piece would be worse than
      // never asking.
      state = const PlayerSetup(loaded: true, piano: true, drums: true);
    }
  }

  /// Records that the settings were shown for this instrument, whether they
  /// were validated or closed.
  void markDone({required bool percussion}) {
    if (state.isDone(percussion: percussion)) return;
    state = percussion
        ? state.copyWith(drums: true)
        : state.copyWith(piano: true);
    unawaited(_persist(percussion ? drumsKey : pianoKey));
  }

  Future<void> _persist(String key) async {
    try {
      await ref.read(preferencesServiceProvider).setString(key, 'true');
    } catch (_) {
      // Best-effort: the answer still holds for this session.
    }
  }
}
