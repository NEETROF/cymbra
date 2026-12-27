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
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'help_questions.freezed.dart';
part 'help_questions.g.dart';

/// A question of the help. The one about the three places is not here: it comes
/// with the places (spec: "A part that is not delivered yet").
enum HelpQuestion { score, wait, points, rankings, profile, device, scoresKept }

@freezed
sealed class HelpState with _$HelpState {
  const factory HelpState({
    /// The open question; null when all are closed. A search opens its first
    /// result until the player chooses.
    HelpQuestion? open,

    /// Whether the player chose what is open since the last search.
    @Default(false) bool chosen,
    @Default('') String query,
  }) = _HelpState;
}

/// Which question of the help is open, and what is searched.
@riverpod
class HelpQuestions extends _$HelpQuestions {
  @override
  HelpState build() => const HelpState();

  /// Opens [question], or closes it when it is the one [shown] open.
  void toggle(HelpQuestion question, {required bool shown}) =>
      state = state.copyWith(open: shown ? null : question, chosen: true);

  void search(String query) => state = HelpState(query: query);
}
