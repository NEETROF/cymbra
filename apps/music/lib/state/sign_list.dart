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

import '../notation/music_signs.dart';
import 'instrument_context.dart';

part 'sign_list.freezed.dart';
part 'sign_list.g.dart';

@freezed
sealed class SignListState with _$SignListState {
  const factory SignListState({
    /// The sign explained beside the list.
    required MusicSign selected,

    /// The theme listed, or null for all of them.
    SignGroup? group,

    /// Whether the search field is open, on a phone.
    @Default(false) bool searching,
    @Default('') String query,
  }) = _SignListState;
}

/// What the sign list shows: the theme, the search and the sign explained.
/// Starts again when the instrument changes, since its signs do.
@riverpod
class SignList extends _$SignList {
  @override
  SignListState build() => SignListState(
    selected: _first(ref.watch(effectiveInstrumentContextProvider)),
  );

  static MusicSign _first(AppInstrument instrument) => switch (instrument) {
    AppInstrument.keyboard => MusicSign.whole,
    AppInstrument.drums => MusicSign.kick,
  };

  void select(MusicSign sign) => state = state.copyWith(selected: sign);

  /// Lists [group] and explains its first sign.
  void show(SignGroup? group) {
    final instrument = ref.read(effectiveInstrumentContextProvider);
    final percussion = instrument == AppInstrument.drums;
    state = state.copyWith(
      group: group,
      selected:
          group?.signs(percussion: percussion).first ?? _first(instrument),
    );
  }

  /// The search goes through every theme.
  void search(String query) =>
      state = state.copyWith(query: query, group: null);

  void openSearch() => state = state.copyWith(searching: true);

  void closeSearch() => state = state.copyWith(searching: false, query: '');
}
