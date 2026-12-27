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

import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'music_data_epoch.g.dart';

/// Goes up each time this device forgets its Music data (change:
/// add-music-data-erasure). A provider that shows any of it watches this, and
/// so starts again from the emptied state.
@Riverpod(keepAlive: true)
class MusicDataEpoch extends _$MusicDataEpoch {
  @override
  int build() => 0;

  void bump() => state++;

  bool _forgetting = false;

  /// Runs [erase], which empties the device, then [bump]s. An answer that arrives
  /// in between is already too late: [isNow] says no from the start.
  Future<void> forget(Future<void> Function() erase) async {
    _forgetting = true;
    try {
      await erase();
    } finally {
      _forgetting = false;
      bump();
    }
  }

  /// Whether nothing was forgotten since [epoch] was read. For work that waited:
  /// what it holds may be from before.
  bool isNow(int epoch) => !_forgetting && state == epoch;
}
