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
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../state/achievements_notifier.dart';
import '../state/course_completion_notifier.dart';
import '../state/curator_profile_notifier.dart';
import '../state/favorites_index_store.dart';
import '../state/imported_soundfonts.dart';
import '../state/kept_profile_store.dart';
import '../state/music_data_erasure.dart';
import '../state/owned_sounds_store.dart';
import '../state/places_unsent.dart' show placesUnsentKey;
import '../state/play_outbox_store.dart';
import '../state/post_play_rating_notifier.dart';
import '../state/practice_settings_store.dart';
import '../state/recent_pieces.dart' show recentPiecesKey;
import '../state/session_summary_store.dart';
import '../state/streak_notifier.dart';
import '../state/today_ledger.dart' show TodayLedger, todayLedgerKey;
import 'catalogue_filing_service.dart';
import 'offline_score_cache.dart';
import 'offline_server_secret_service.dart';
import 'preferences_service.dart';
import 'soundfont_importer.dart';

part 'music_local_data.g.dart';

/// The Music data this device keeps (change: add-music-data-erasure): what the
/// player did and imported, not how the device is set up. The session, the
/// language, the theme, the calibration, the instruments and the consent stay.
abstract class MusicLocalData {
  /// Forgets it all for [userId]. Never throws: a part that cannot be emptied
  /// does not keep the others.
  Future<void> erase(String userId);

  /// Forgets what the server has of [userId], who signs out: it comes back with
  /// them. A part that still holds something unsent stays whole, for them alone
  /// (change: add-music-sign-out). Never throws.
  Future<void> eraseSent(String userId);
}

class DeviceMusicLocalData implements MusicLocalData {
  DeviceMusicLocalData(this._ref);

  final Ref _ref;

  /// The preferences that hold Music data of the device as a whole. Read by its test, which checks
  /// that a new key of the app is sorted into erased or kept.
  static const List<String> keys = [
    ...CourseCompletion.keys,
    SessionSummaryStore.prefsKey,
    PracticeSettingsStore.prefsKey,
    StreakRecoveryCue.prefsKey,
    PostPlayRating.prefsKey,
    CuratorActivitySeen.prefsKey,
    AchievementsSeen.prefsKey,
    ImportedSoundFonts.prefsKey,
    OnDeviceFilingService.prefsKey,
  ];

  @override
  Future<void> erase(String userId) async {
    final prefs = _ref.read(preferencesServiceProvider);
    // The registry says where the files are: before its key goes.
    for (final key in [
      ImportedSoundFonts.prefsKey,
      ImportedSoundFonts.keyOf(userId),
    ]) {
      await _try(() async {
        final importer = _ref.read(soundFontImporterProvider);
        final registry = await prefs.getString(key);
        for (final entry in ImportedSoundFonts.decode(registry) ?? const []) {
          await importer.deleteImport(entry);
        }
      });
    }
    for (final key in [
      ...keys,
      for (final key in CourseCompletion.keys)
        CourseCompletion.keyOf(key, userId),
      ImportedSoundFonts.keyOf(userId),
    ]) {
      await _try(() => prefs.remove(key));
    }
    await _try(() => _ref.read(playOutboxStoreProvider).removeAllOf(userId));
    await _try(() => prefs.remove(recentPiecesKey(userId)));
    await _try(() => prefs.remove(OwnedSoundsStore.keyOf(userId)));
    await _try(() => prefs.remove(todayLedgerKey(userId)));
    await _try(() => prefs.remove(placesUnsentKey(userId)));
    await _try(() => prefs.remove(KeptProfileStore.keyOf(userId)));
    // Written again by the erasure of the data, not by the deletion of the account.
    await _try(() => prefs.remove(MusicDataErasure.markKey(userId)));
    await _try(() => _ref.read(favoritesIndexStoreProvider).clear(userId));
    await _try(() => _ref.read(offlineScoreCacheProvider).purgeAll());
    await _try(
      () => _ref.read(offlineServerSecretServiceProvider).clear(userId),
    );
  }

  @override
  Future<void> eraseSent(String userId) async {
    final prefs = _ref.read(preferencesServiceProvider);
    await _try(() async {
      final plays = await _ref.read(playOutboxStoreProvider).all();
      final waiting = plays.any((play) => play.userId == userId);
      final placesUnsent = await prefs.getString(placesUnsentKey(userId));
      // The pieces carry the score of a play that waits.
      if (waiting || placesUnsent != null) return;
      await prefs.remove(recentPiecesKey(userId));
    });
    await _try(() async {
      final today = await prefs.getString(todayLedgerKey(userId));
      if (TodayLedger.unsentIn(today) > 0) return;
      await prefs.remove(todayLedgerKey(userId));
    });
    await _try(() async {
      final unsent = await prefs.getString(
        CourseCompletion.keyOf(CourseCompletion.unsentKey, userId),
      );
      if (unsent != null && unsent != '[]') return;
      for (final key in CourseCompletion.keys) {
        // The best of each exercise is on this device only.
        if (key == CourseCompletion.stepBestKey) continue;
        await prefs.remove(CourseCompletion.keyOf(key, userId));
      }
    });
    await _try(() => prefs.remove(OwnedSoundsStore.keyOf(userId)));
    await _try(() => prefs.remove(KeptProfileStore.keyOf(userId)));
  }

  Future<void> _try(Future<void> Function() step) async {
    try {
      await step();
    } catch (e) {
      debugPrint('local Music data: a part was not emptied ($e)');
    }
  }
}

@Riverpod(keepAlive: true)
MusicLocalData musicLocalData(Ref ref) => DeviceMusicLocalData(ref);
