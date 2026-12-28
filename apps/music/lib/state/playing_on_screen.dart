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

part 'playing_on_screen.g.dart';

/// Whether the player chose to play this piece on the screen, without an
/// instrument. Forgotten when the player screen closes.
@riverpod
class PlayingOnScreen extends _$PlayingOnScreen {
  @override
  bool build() => false;

  void choose() => state = true;
}
