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
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/connectivity_service.dart';
import '../services/music_data_service.dart';
import '../services/music_local_data.dart';
import '../services/preferences_service.dart';
import 'music_data_epoch.dart';
import 'session_notifier.dart';

part 'music_data_erasure.g.dart';

/// Where the erasure the player asked for stands.
enum MusicErasure { idle, running, done, failed }

/// Erases the player's Music data (change: add-music-data-erasure), and brings
/// this device in line with an erasure asked for on another one.
///
/// The server keeps the time of the last erasure. This device keeps the one it
/// has applied. While the server's is newer, what is stored here is from before:
/// it is emptied before anything is sent.
@Riverpod(keepAlive: true)
class MusicDataErasure extends _$MusicDataErasure {
  static String markKey(String userId) => 'music_erased_at:$userId';

  /// The player whose data is known to be up to date since the last contact.
  String? _checked;
  Future<bool>? _checking;

  @override
  MusicErasure build() {
    // A sign-in, or a return of the network: contact with the server again.
    ref.listen(currentUserIdProvider, (_, userId) {
      if (userId != null) unawaited(refresh());
    });
    final online = ref
        .watch(connectivityServiceProvider)
        .onOnline
        .listen((_) => unawaited(refresh()));
    ref.onDispose(online.cancel);
    return MusicErasure.idle;
  }

  /// Asks the server again, even if this device was up to date before.
  Future<bool> refresh() {
    _checked = null;
    return ensureFresh();
  }

  /// Whether this device may send Music data: it holds nothing from before an
  /// erasure. Empties it first when it does. False when nobody is signed in or
  /// the server did not answer: then nothing is sent and nothing is emptied.
  Future<bool> ensureFresh() async {
    final userId = ref.read(currentUserIdProvider);
    if (userId == null) return false;
    if (_checked == userId) return true;
    // One question at a time, whoever asks.
    final running = _checking;
    if (running != null) {
      await running;
      return _checked == userId;
    }
    final check = _check(userId);
    _checking = check;
    try {
      return await check;
    } finally {
      _checking = null;
    }
  }

  Future<bool> _check(String userId) async {
    try {
      final erasedAt = await ref.read(musicDataServiceProvider).erasedAt();
      if (erasedAt > await knownErasedAt()) await _forget(userId, erasedAt);
      _checked = userId;
      return true;
    } catch (e) {
      debugPrint('Music data state not read ($e)');
      return false;
    }
  }

  /// Erases everything, on the server first. This device forgets its own copy
  /// only once the server has confirmed.
  Future<void> erase() async {
    final userId = ref.read(currentUserIdProvider);
    if (userId == null || state == MusicErasure.running) return;
    state = MusicErasure.running;
    try {
      final erasedAt = await ref.read(musicDataServiceProvider).eraseMyData();
      await _forget(userId, erasedAt);
      _checked = userId;
      state = MusicErasure.done;
    } catch (e) {
      debugPrint('Music data not erased ($e)');
      // The answer may be what was lost: ask again before anything is sent.
      _checked = null;
      state = MusicErasure.failed;
    }
  }

  Future<void> _forget(String userId, int erasedAt) =>
      ref.read(musicDataEpochProvider.notifier).forget(() async {
        await ref.read(musicLocalDataProvider).erase(userId);
        await ref
            .read(preferencesServiceProvider)
            .setString(markKey(userId), '$erasedAt');
      });

  /// The last erasure applied on this device for the player signed in, 0 if none.
  Future<int> knownErasedAt() async {
    final userId = ref.read(currentUserIdProvider);
    if (userId == null) return 0;
    try {
      final stored = await ref
          .read(preferencesServiceProvider)
          .getString(markKey(userId));
      return int.tryParse(stored ?? '') ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// The time to give something done now. The server ignores what is dated
  /// before the erasure, and the clock of this device may be late.
  Future<int> stamp(DateTime now) async =>
      math.max(now.millisecondsSinceEpoch, await knownErasedAt() + 1);
}
