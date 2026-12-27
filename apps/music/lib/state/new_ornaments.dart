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

import 'coaching_notifier.dart';
import 'note_ornament.dart';
import 'player_notifier.dart';

part 'new_ornaments.g.dart';

CoachHint _hintOf(OrnamentKind kind) => switch (kind) {
  OrnamentKind.trill => CoachHint.ornamentTrill,
  OrnamentKind.mordent => CoachHint.ornamentMordent,
  OrnamentKind.lowerMordent => CoachHint.ornamentLowerMordent,
  OrnamentKind.turn => CoachHint.ornamentTurn,
};

/// The ornaments of the piece this device never explained, each as it is first
/// written in it: they are explained before its first note, two at a time.
@riverpod
class NewOrnaments extends _$NewOrnaments {
  /// How many one window holds.
  static const int atOnce = 2;

  @override
  List<NoteOrnament> build() => const [];

  /// Looks for them in the piece just opened.
  void look() {
    final coaching = ref.read(coachingProvider);
    final found = <OrnamentKind, NoteOrnament>{};
    for (final note in ref.read(playerProvider).notes) {
      if (note.ornament case final ornament?
          when coaching.shouldShow(_hintOf(ornament.kind))) {
        found.putIfAbsent(ornament.kind, () => ornament);
      }
    }
    // The trill first, as drawn.
    state = [for (final kind in OrnamentKind.values) ?found[kind]];
  }

  /// The player has read those shown: they never come back on this device.
  void understood() {
    final coaching = ref.read(coachingProvider.notifier);
    for (final ornament in state.take(atOnce)) {
      coaching.markSeen(_hintOf(ornament.kind));
    }
    state = state.skip(atOnce).toList();
  }
}
