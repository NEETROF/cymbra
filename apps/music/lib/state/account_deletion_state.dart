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

import 'package:freezed_annotation/freezed_annotation.dart';

import '../services/auth_service.dart';

part 'account_deletion_state.freezed.dart';

/// Where the deletion of the account stands (change: restyle-music-app).
@freezed
sealed class AccountDeletionState with _$AccountDeletionState {
  /// Nothing asked yet, or the player closed the Google or Apple window.
  const factory AccountDeletionState.idle() = AccountDeletionIdle;

  /// Checking who asks, then deleting. Cannot be interrupted.
  const factory AccountDeletionState.running() = AccountDeletionRunning;

  /// Nothing was deleted.
  const factory AccountDeletionState.failed(AuthException cause) =
      AccountDeletionFailed;
}
