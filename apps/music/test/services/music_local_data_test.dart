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
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:music/services/music_local_data.dart';
import 'package:music/services/offline_score_cache.dart';
import 'package:music/services/offline_server_secret_service.dart';
import 'package:music/services/preferences_service.dart';
import 'package:music/services/soundfont_importer.dart';
import 'package:music/state/course_completion_notifier.dart';
import 'package:music/state/imported_soundfonts.dart';
import 'package:music/state/play_session_envelope.dart';

import '../support/prefs_fakes.dart';
import '../support/soundfont_fakes.dart';
@GenerateNiceMocks([
  MockSpec<OfflineScoreCache>(),
  MockSpec<OfflineServerSecretService>(),
])
import 'music_local_data_test.mocks.dart';

/// How the device is set up, and what the app needs to run: an erasure leaves
/// it. Each file of the app that stores something is here or in
/// [_erasedFiles].
const _keptFiles = {
  'state/app_locale.dart',
  'state/app_theme_choice.dart',
  'state/coaching_notifier.dart',
  'state/drum_input_mapping_notifier.dart',
  'state/input_calibration_notifier.dart',
  'state/instrument_context.dart',
  // The mark itself: without it, this device would empty itself again.
  'state/music_data_erasure.dart',
  'state/onboarding_notifier.dart',
  'state/player_input_source.dart',
  'state/player_preferences.dart',
  // Whether the play settings were already shown, like the first-launch help.
  'state/player_setup.dart',
  'state/selected_audio_input.dart',
  // Both fall back by themselves when the sound is gone.
  'state/selected_kit.dart',
  'state/selected_piano.dart',
  // Who is signed in: forgotten with the session.
  'state/session_notifier.dart',
  'state/update_notifier.dart',
  // A choice about privacy, and counts that name nobody.
  'state/usage_consent.dart',
  'state/usage_outbox_store.dart',
  'services/update/rollout_bucket.dart',
  // The public list of courses.
  'services/course_catalog_service.dart',
};

const _erasedFiles = {
  'services/catalogue_filing_service.dart',
  'state/achievements_notifier.dart',
  'state/course_completion_notifier.dart',
  'state/curator_profile_notifier.dart',
  'state/kept_profile_store.dart',
  'state/favorites_index_store.dart',
  'state/imported_soundfonts.dart',
  'state/owned_sounds_store.dart',
  'state/places_unsent.dart',
  'state/play_outbox_store.dart',
  'state/post_play_rating_notifier.dart',
  'state/practice_settings_store.dart',
  'state/recent_pieces.dart',
  'state/session_summary_store.dart',
  'state/streak_notifier.dart',
  'state/today_ledger.dart',
};

Map<String, dynamic> _played(String userId) => PlaySessionEnvelope(
  sessionId: 'of-$userId',
  userId: userId,
  scoreId: 'p',
  playedAtMs: 1,
  tzOffsetMinutes: 0,
  overallSyncPct: 75,
  sessionResultJson: '{}',
).toJson();

void main() {
  const sounds =
      '[{"id":"a","label":"A","kind":"user","source":"/x/a.sf2"},'
      '{"id":"b","label":"B","kind":"user","source":"/x/b.sf2"}]';
  late FakePreferencesService prefs;
  late FakeSoundFontImporter importer;
  late MockOfflineScoreCache cache;
  late MockOfflineServerSecretService secret;

  setUp(() {
    importer = FakeSoundFontImporter();
    cache = MockOfflineScoreCache();
    secret = MockOfflineServerSecretService();
    prefs = FakePreferencesService({
      for (final key in DeviceMusicLocalData.keys) key: 'x',
      'imported_soundfonts': sounds,
      'playOutbox': jsonEncode([_played('u1'), _played('u2')]),
      'favorites-index:u1': 'x',
      'recent_pieces:u1': 'x',
      'sounds_owned:u1': 'x',
      'daily_session:u1': 'x',
      'sounds_owned:u2': 'x',
      'recent_pieces:u2': 'x',
      'recent_pieces:guest': 'x',
      'music_erased_at:u1': '5',
      'favorites-index:u2': 'x',
      'app_language': 'fr',
      'player_prefs': 'x',
    });
  });

  MusicLocalData device() {
    final c = ProviderContainer(
      overrides: [
        preferencesServiceProvider.overrideWithValue(prefs),
        soundFontImporterProvider.overrideWithValue(importer),
        offlineScoreCacheProvider.overrideWithValue(cache),
        offlineServerSecretServiceProvider.overrideWithValue(secret),
      ],
    );
    addTearDown(c.dispose);
    return c.read(musicLocalDataProvider);
  }

  Future<void> erase() => device().erase('u1');

  test('forgets the data and the files, keeps the settings', () async {
    await erase();
    expect(prefs.store, {
      'sounds_owned:u2': 'x',
      'playOutbox': jsonEncode([_played('u2')]),
      'favorites-index:u2': 'x',
      'recent_pieces:u2': 'x',
      'recent_pieces:guest': 'x',
      'app_language': 'fr',
      'player_prefs': 'x',
    });
    expect([for (final e in importer.deleted) e.id], ['a', 'b']);
    verify(cache.purgeAll()).called(1);
    verify(secret.clear('u1')).called(1);
  });

  group('signing out', () {
    String lessons(String key) => CourseCompletion.keyOf(key, 'u1');
    final own = {
      lessons(CourseCompletion.prefsKey): '["l1"]',
      lessons(CourseCompletion.unsentKey): '[]',
      'daily_session:u1': '{}',
      'recent_pieces:u1': 'x',
    };
    final kept = {
      lessons(CourseCompletion.stepBestKey): '{"l1#1": 90}',
      ImportedSoundFonts.keyOf('u1'): sounds,
      'recent_pieces:u2': 'x',
      CourseCompletion.keyOf(CourseCompletion.prefsKey, 'u2'): '["l2"]',
    };

    test('forgets what the server has, and nobody else', () async {
      prefs = FakePreferencesService({...own, ...kept, 'sounds_owned:u1': 'x'});
      prefs.store['profile_kept:u1'] = 'x';
      await device().eraseSent('u1');
      expect(prefs.store, kept);
      expect(importer.deleted, isEmpty);
    });

    test('keeps what was not sent', () async {
      final waiting = {
        ...own,
        ...kept,
        lessons(CourseCompletion.unsentKey): '["l1"]',
        'daily_session:u1': '{"unsent":[["lesson","l1","2027-01-01",1]]}',
        'playOutbox': jsonEncode([_played('u1')]),
      };
      prefs = FakePreferencesService({...waiting});
      await device().eraseSent('u1');
      expect(prefs.store, waiting);
    });
  });

  test('a part that fails does not keep the others', () async {
    when(cache.purgeAll()).thenThrow(const FileSystemException('busy'));
    await erase();
    verify(secret.clear('u1')).called(1);
    expect(prefs.store['playOutbox'], isNot(contains('u1')));
  });

  test('everything the app stores is sorted into erased or kept', () {
    final lib = Directory('lib');
    final storing = {
      for (final file in lib.listSync(recursive: true).whereType<File>())
        if (file.path.endsWith('.dart') &&
            !file.path.endsWith('.g.dart') &&
            !file.path.contains('lib/src/') &&
            !file.path.endsWith('services/preferences_service.dart') &&
            RegExp(r'\.setString\(').hasMatch(file.readAsStringSync()))
          file.path.substring('lib/'.length),
    };
    expect(
      storing.difference({..._keptFiles, ..._erasedFiles}),
      isEmpty,
      reason:
          'Is it Music data of the player? Then add its key to '
          'DeviceMusicLocalData, else name the file in _keptFiles.',
    );
  });
}
