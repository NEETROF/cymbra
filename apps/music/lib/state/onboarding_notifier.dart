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

part 'onboarding_notifier.freezed.dart';
part 'onboarding_notifier.g.dart';

/// First-run flow state (change: add-welcome-onboarding, D1/D7).
///
/// [loaded] is false until the persisted flags have been read, so the gate shows
/// a neutral splash instead of flashing the first launch at a returning user.
/// [welcomeSeen] is the one-time marker that the first launch is over; it also
/// covers the former welcome pages, so an update shows neither.
///
/// [tryRunScore] is the score, from 0 to 100, of the no-account try once it
/// produced an end-of-session summary, so the welcome offers sign-in only after a *real* run. It is
/// session-scoped — deliberately not persisted.
@freezed
sealed class OnboardingState with _$OnboardingState {
  const OnboardingState._();

  const factory OnboardingState({
    @Default(false) bool loaded,
    @Default(false) bool welcomeSeen,
    double? tryRunScore,
  }) = _OnboardingState;

  /// Whether the first launch is the surface to show now.
  bool get needsWelcome => loaded && !welcomeSeen;
}

/// Remembers whether the first launch is over. It never requires an account and
/// is always skippable — [completeWelcome] is called by every way out.
///
/// The marker is persisted through the injectable [preferencesServiceProvider]
/// seam (a fake in tests, `shared_preferences` in production), so the first
/// launch appears exactly once per device.
@Riverpod(keepAlive: true)
class Onboarding extends _$Onboarding {
  /// Preferences key for "the welcome has been seen (or skipped)".
  static const String welcomePrefsKey = 'onboarding_welcome_seen';

  @override
  OnboardingState build() {
    _restore();
    return const OnboardingState();
  }

  Future<void> _restore() async {
    final prefs = ref.read(preferencesServiceProvider);
    String? welcome;
    try {
      welcome = await prefs.getString(welcomePrefsKey);
    } catch (_) {
      // Storage unavailable → treat it as done rather than trapping the user in
      // a first launch that can never be recorded as finished.
      state = const OnboardingState(loaded: true, welcomeSeen: true);
      return;
    }
    state = OnboardingState(loaded: true, welcomeSeen: welcome == 'true');
  }

  /// Records the welcome as seen — from the skip action *and* from finishing it,
  /// so it never reappears either way.
  Future<void> completeWelcome() async {
    if (state.welcomeSeen) return;
    state = state.copyWith(welcomeSeen: true);
    await _persist(welcomePrefsKey);
  }

  /// Records that the no-account try finished a scored run (its summary was
  /// produced), so the welcome can offer sign-in when the player is left.
  void markTryRunFinished(double score) =>
      state = state.copyWith(tryRunScore: score);

  /// Clears the try marker once the welcome has acted on it.
  void clearTryRun() => state = state.copyWith(tryRunScore: null);

  /// Best-effort write: the in-memory flag already advanced the flow, so a
  /// storage failure costs at most one extra showing on the next launch.
  Future<void> _persist(String key) async {
    try {
      await ref.read(preferencesServiceProvider).setString(key, 'true');
    } catch (_) {}
  }
}
