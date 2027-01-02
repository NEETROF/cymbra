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

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/preferences_service.dart';
import 'music_data_epoch.dart';
import 'session_notifier.dart';

part 'places_unsent.g.dart';

String placesUnsentKey(String userId) => 'places_unsent:$userId';

/// Whether the server lacks a change of the pieces in progress (change:
/// add-music-sync-line). Kept, so that it is still known after a restart without
/// network.
@Riverpod(keepAlive: true)
class PlacesUnsent extends _$PlacesUnsent {
  @override
  bool build() {
    ref.watch(musicDataEpochProvider);
    final userId = ref.watch(currentUserIdProvider);
    if (userId != null) unawaited(_restore(userId));
    return false;
  }

  Future<void> _restore(String userId) async {
    final epochs = ref.read(musicDataEpochProvider.notifier);
    final epoch = ref.read(musicDataEpochProvider);
    final stored = await _try(
      (prefs) => prefs.getString(placesUnsentKey(userId)),
    );
    if (stored == null || !epochs.isNow(epoch)) return;
    if (ref.read(currentUserIdProvider) == userId) state = true;
  }

  /// An answer may come once the app closed, or for a former player: it is ignored.
  Future<void> set(String userId, {required bool unsent}) async {
    await _try((prefs) async {
      if (ref.read(currentUserIdProvider) != userId) return;
      state = unsent;
      await (unsent
          ? prefs.setString(placesUnsentKey(userId), '1')
          : prefs.remove(placesUnsentKey(userId)));
    });
  }

  /// Without storage it is only known until the app closes.
  Future<T?> _try<T>(Future<T> Function(PreferencesService prefs) use) async {
    try {
      return await use(ref.read(preferencesServiceProvider));
    } catch (_) {
      return null;
    }
  }
}
