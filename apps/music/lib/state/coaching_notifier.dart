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

import '../services/preferences_service.dart';

part 'coaching_notifier.freezed.dart';
part 'coaching_notifier.g.dart';

/// The one-time hints delivered through the shared coaching mechanism (change:
/// add-welcome-onboarding, D4). Each hint is shown at the **first relevant use**
/// of its feature and never again once dismissed.
enum CoachHint {
  /// How points, badges and the shop work, on the first visit to the rewards
  /// surface (change: add-curation-rewards).
  rewards('coach_rewards_seen'),

  /// What making a profile public means, next to the visibility control
  /// (change: add-public-curator-profiles). The age gate itself is a required
  /// legal step and is deliberately **not** a one-time hint.
  goingPublic('coach_going_public_seen'),

  /// The guided in-context player sequence (D8) has run at least once.
  playerTour('coach_player_tour_seen'),

  /// The ornament signs, each explained before the first piece that has it.
  ornamentTrill('coach_ornament_trill_seen'),
  ornamentMordent('coach_ornament_mordent_seen'),
  ornamentLowerMordent('coach_ornament_lower_mordent_seen'),
  ornamentTurn('coach_ornament_turn_seen');

  const CoachHint(this.prefsKey);

  /// Preferences key under which this hint's "seen" flag lives.
  final String prefsKey;
}

/// One step of the guided tour of the player, in the order it is walked.
enum PlayerCoachStep {
  waitMode,

  /// Choosing a few measures on the bar.
  passage,
  views,
  settings,

  /// The long press on a sign of the score.
  sign;

  /// The step after this one, or `null` when this is the last.
  PlayerCoachStep? get next {
    final i = index + 1;
    return i < values.length ? values[i] : null;
  }
}

/// State of the shared coaching system.
///
/// [loaded] is false until the persisted flags arrive, so a hint never flashes
/// at a returning user. [step] is the active guided-sequence step (`null` when
/// the sequence is not running), and [replayArmed] records a replay requested
/// from the help surface, which runs the next time the player is opened.
@freezed
sealed class CoachingState with _$CoachingState {
  const CoachingState._();

  const factory CoachingState({
    @Default(false) bool loaded,
    @Default(<CoachHint>{}) Set<CoachHint> seen,
    PlayerCoachStep? step,
    @Default(false) bool replayArmed,
  }) = _CoachingState;

  /// Whether [hint] should be shown now: the flags are known and it was never
  /// dismissed on this device.
  bool shouldShow(CoachHint hint) => loaded && !seen.contains(hint);

  /// Whether the guided player sequence is currently running.
  bool get tourRunning => step != null;

  /// Whether the tour comes before the next piece: never seen on this device,
  /// or asked for again in the help.
  bool get tourWaiting =>
      loaded && (replayArmed || !seen.contains(CoachHint.playerTour));
}

/// The coaching controller (D9): owns the "seen" set and the guided-sequence
/// step, so every hint and the player walk-through share one mechanism, one
/// store, and one set of rules. All logic lives here — the overlay widget only
/// renders what this exposes — which keeps it unit-testable without native
/// storage (persistence goes through the injectable [preferencesServiceProvider]
/// seam: a fake in tests, `shared_preferences` in production).
@Riverpod(keepAlive: true)
class Coaching extends _$Coaching {
  @override
  CoachingState build() {
    _restore();
    return const CoachingState();
  }

  Future<void> _restore() async {
    final prefs = ref.read(preferencesServiceProvider);
    final seen = <CoachHint>{};
    try {
      for (final hint in CoachHint.values) {
        if (await prefs.getString(hint.prefsKey) == 'true') seen.add(hint);
      }
    } catch (_) {
      // Storage unavailable → treat everything as seen so we never nag on a
      // device whose preferences cannot record the dismissal.
      state = CoachingState(loaded: true, seen: CoachHint.values.toSet());
      return;
    }
    state = state.copyWith(loaded: true, seen: seen);
  }

  /// Records [hint] as seen so it never appears again. Best-effort persistence:
  /// the in-memory set already suppresses it for this session.
  Future<void> markSeen(CoachHint hint) async {
    if (state.seen.contains(hint)) return;
    state = state.copyWith(seen: {...state.seen, hint});
    try {
      await ref
          .read(preferencesServiceProvider)
          .setString(hint.prefsKey, 'true');
    } catch (_) {}
  }

  /// Starts the tour when it is waiting ([CoachingState.tourWaiting]); a no-op
  /// otherwise.
  void startPlayerTour() {
    if (state.tourRunning || !state.tourWaiting) return;
    state = state.copyWith(step: PlayerCoachStep.values.first);
  }

  /// Advances to the next control; finishing the last one ends the sequence.
  void nextStep() {
    final current = state.step;
    if (current == null) return;
    final next = current.next;
    if (next == null) {
      _endTour();
      return;
    }
    state = state.copyWith(step: next);
  }

  /// Leaves the sequence at any point — it never blocks playing, and it is not
  /// shown again (it stays replayable from help).
  void skipTour() {
    if (!state.tourRunning) return;
    _endTour();
  }

  void _endTour() {
    state = state.copyWith(step: null, replayArmed: false);
    markSeen(CoachHint.playerTour);
  }

  /// Arms a replay from the help surface: the guided sequence runs again the
  /// next time the user opens a score (that is where the controls live).
  void armPlayerTourReplay() => state = state.copyWith(replayArmed: true);
}
