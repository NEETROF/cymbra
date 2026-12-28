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

import '../l10n/gen/app_localizations.dart';
import '../state/coaching_notifier.dart';
import 'coach_target.dart';

/// Localized copy of a coaching hint or guided step.
typedef CoachCopy = ({String title, String body});

/// The copy for a one-time hint. Single source of truth: the hint itself, and
/// the help surface that lets a user re-read it, use the same strings.
CoachCopy coachHintCopy(AppLocalizations l10n, CoachHint hint) =>
    switch (hint) {
      CoachHint.rewards => (
        title: l10n.coachRewardsTitle,
        body: l10n.coachRewardsBody,
      ),
      CoachHint.goingPublic => (
        title: l10n.coachGoingPublicTitle,
        body: l10n.coachGoingPublicBody,
      ),
      CoachHint.playerTour => (
        title: l10n.coachPlayerTourTitle,
        body: l10n.coachPlayerTourBody,
      ),
      // Shown with the notes of the piece, by `NewOrnamentsWindow`.
      CoachHint.ornamentTrill => (
        title: l10n.ornamentTrillName,
        body: l10n.ornamentEasier,
      ),
      CoachHint.ornamentMordent => (
        title: l10n.ornamentMordentName,
        body: l10n.ornamentEasier,
      ),
      CoachHint.ornamentLowerMordent => (
        title: l10n.ornamentLowerMordentName,
        body: l10n.ornamentEasier,
      ),
      CoachHint.ornamentTurn => (
        title: l10n.ornamentTurnName,
        body: l10n.ornamentEasier,
      ),
    };

/// The copy for one step of the guided tour, in the words of the instrument and
/// for the views the device has.
CoachCopy playerCoachCopy(
  AppLocalizations l10n,
  PlayerCoachStep step, {
  required bool percussion,
  required bool compact,
}) => switch (step) {
  PlayerCoachStep.waitMode => (
    title: l10n.playerWaitForMe,
    body: l10n.tourWaitBody,
  ),
  PlayerCoachStep.passage => (
    title: l10n.tourPassageTitle,
    body: l10n.tourPassageBody,
  ),
  PlayerCoachStep.views => (
    title: l10n.tourViewsTitle,
    body: switch ((percussion, compact)) {
      (true, true) => l10n.tourViewsDrumsBodyShort,
      (true, false) => l10n.tourViewsDrumsBody,
      (false, true) => l10n.tourViewsBodyShort,
      (false, false) => l10n.tourViewsBody,
    },
  ),
  PlayerCoachStep.settings => (
    title: l10n.tourSettingsTitle,
    body: percussion ? l10n.tourSettingsDrumsBody : l10n.tourSettingsBody,
  ),
  PlayerCoachStep.sign => (title: l10n.tourSignTitle, body: l10n.tourSignBody),
};

/// The control each step points at; the sign is found in the score.
extension PlayerCoachStepAnchor on PlayerCoachStep {
  CoachAnchor? get anchor => switch (this) {
    PlayerCoachStep.waitMode => CoachAnchor.waitMode,
    PlayerCoachStep.passage => CoachAnchor.passage,
    PlayerCoachStep.views => CoachAnchor.views,
    PlayerCoachStep.settings => CoachAnchor.settings,
    PlayerCoachStep.sign => null,
  };
}
