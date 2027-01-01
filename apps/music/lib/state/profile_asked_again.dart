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

part 'profile_asked_again.g.dart';

/// Counts how often the profile was asked for again once the network was back
/// (change: keep-music-profile-offline). What the profile shows listens to it, and
/// reads itself again.
@Riverpod(keepAlive: true)
class ProfileAskedAgain extends _$ProfileAskedAgain {
  @override
  int build() => 0;

  void ask() => state++;
}
