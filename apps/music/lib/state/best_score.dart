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

import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'leaderboard.dart';
import 'leaderboard_notifier.dart';
import 'session_notifier.dart';

part 'best_score.g.dart';

/// The player's best score on a catalogue piece, from 0 to 100, whatever the
/// way it was played. Null without an account, off line, or before a first run.
@riverpod
Future<double?> bestScore(Ref ref, String catalogId) async {
  if (!ref.watch(canUseOnlineServicesProvider)) return null;
  final boards = await Future.wait([
    for (final mode in LeaderboardMode.values)
      ref.watch(leaderboardProvider(catalogId, mode).future),
  ]);
  final own = [
    for (final board in boards)
      if (board.own case final own?) own.subscore,
  ];
  return own.isEmpty ? null : own.reduce(math.max);
}
