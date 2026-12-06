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

/// Stands in for the app's file: replaying one's mistakes on the score, which
/// the prototype does not have. The twin's summary never asks for it.
library;

import 'package:flutter/widgets.dart';

import '../state/player_data.dart';
import '../state/session_summary.dart';

class ReplayScore {
  const ReplayScore();

  factory ReplayScore.fromPlayer(PlayerData data) => const ReplayScore();
}

Future<void> showMistakeReplay(
  BuildContext context,
  ReplayScore score,
  SessionResult result,
) async {}
