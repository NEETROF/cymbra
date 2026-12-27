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

import 'session_notifier.dart';

part 'sign_out_everywhere.g.dart';

/// Ends every session of the account (change: restyle-music-app). A failure
/// leaves the player signed in here, and is told by whoever listens.
@riverpod
class SignOutEverywhere extends _$SignOutEverywhere {
  @override
  FutureOr<void> build() {}

  Future<void> run() async {
    if (state.isLoading) return;
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(
      ref.read(sessionNotifierProvider.notifier).signOutEverywhere,
    );
  }
}
