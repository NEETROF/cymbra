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

/// Pre-start countdown timing (pure, host-testable).
///
/// A 3…2…1 shown before playback begins so the player has time to get ready,
/// one second each. It disappears as the countdown reaches 0, before the first
/// note.
const double kCountdownStartMs = 3000;

/// The label to show for a countdown with [remainingMs] left: `"3"`…`"1"`, or
/// null when the countdown is over (nothing to show).
String? countdownLabel(double remainingMs) =>
    remainingMs <= 0 ? null : (remainingMs / 1000).ceil().toString();
