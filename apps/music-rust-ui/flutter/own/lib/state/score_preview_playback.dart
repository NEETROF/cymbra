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

/// Stands in for the app's file: the catalogue's audio teasers. A bundled score
/// has none, and nothing ever plays.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

class ScorePreviewPlaybackState {
  const ScorePreviewPlaybackState();

  String? get playingId => null;

  String? get loadingId => null;

  Set<String> get missing => const {};
}

final scorePreviewPlaybackProvider =
    NotifierProvider<ScorePreviewPlayback, ScorePreviewPlaybackState>(
      ScorePreviewPlayback.new,
    );

class ScorePreviewPlayback extends Notifier<ScorePreviewPlaybackState> {
  @override
  ScorePreviewPlaybackState build() => const ScorePreviewPlaybackState();

  bool isPlaying(String catalogId) => false;

  Future<void> toggle(String catalogId) async {}

  Future<void> stop() async {}
}
