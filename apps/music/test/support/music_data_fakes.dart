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

import 'package:flutter_test/flutter_test.dart';
import 'package:music/services/connectivity_service.dart';
import 'package:music/services/music_data_service.dart';
import 'package:music/services/play_sync_service.dart';
import 'package:music/state/account_pieces.dart';
import 'package:music/state/play_activity.dart';

/// A server that remembers its erasure, so that a test can erase on one device
/// and look at another. [error] makes every call fail.
class FakeMusicDataService implements MusicDataService {
  FakeMusicDataService({this.mark = 0, this.error});

  /// The time of the last erasure, 0 for none.
  int mark;
  Object? error;
  int erasures = 0;
  int reads = 0;

  @override
  Future<int> eraseMyData() async {
    if (error case final error?) throw error;
    erasures++;
    return mark += 1000;
  }

  @override
  Future<int> erasedAt() async {
    reads++;
    if (error case final error?) throw error;
    return mark;
  }
}

/// A network that never changes: the plugin has no answer in a test.
class SteadyNetwork implements ConnectivityService {
  const SteadyNetwork();

  @override
  Future<bool> isOnline() async => true;
  @override
  Future<bool> isDefinitelyOffline() async => false;
  @override
  Stream<void> get onOnline => const Stream.empty();
  @override
  Stream<bool> get onlineStatus => const Stream.empty();
}

/// A server on which nothing was ever played.
class NothingPlayed extends Fake implements PlaySyncService {
  @override
  Future<List<AccountPiece>> playedPieces() async => const [];
  @override
  Future<PlayActivity> getPlayActivity(String userId) async =>
      PlayActivity.empty;
}
