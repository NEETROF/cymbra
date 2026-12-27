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
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/offline_score_cache.dart';
import 'music_data_epoch.dart';
import 'on_device_scores.dart';
import 'score_catalog.dart';

part 'playable_now.g.dart';

/// How many pieces the largest drawing shows.
const int kPlayableNowCount = 4;

/// The score from which a piece is no longer one to resume, but to replay.
const int kReplayFrom = 60;

/// A few pieces that really open without a network, for the current instrument.
///
/// Unlike [onDeviceScores], which only asks whether a file is there, each copy
/// is read: one that is damaged or can no longer be deciphered is left out.
@riverpod
Future<List<CatalogEntry>> playableNow(Ref ref) async {
  // An erasure empties the copies too: look at them again.
  ref.watch(musicDataEpochProvider);
  final cache = ref.watch(offlineScoreCacheProvider);
  final found = <CatalogEntry>[];
  for (final entry in await ref.watch(onDeviceScoresProvider.future)) {
    if (found.length == kPlayableNowCount) break;
    final key = offlineCacheKeyFor(entry);
    if (key == null || await cache.read(key) != null) found.add(entry);
  }
  return found;
}
