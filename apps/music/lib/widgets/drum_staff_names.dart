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
import '../painters/drum_staff.dart';
import '../state/drum_kit.dart';
import '../state/player_data.dart';
import 'kit_piece_labels.dart';

/// The names and the count shown with the notation of the drum part being
/// played, or null for any other score.
DrumStaff? drumStaffOf(
  AppLocalizations l10n,
  PlayerData data, {
  bool compact = false,
}) {
  if (!data.isPercussion) return null;
  TimedNote? firstOf(bool Function(int gm) belongs) {
    for (final n in data.notes) {
      if (n.diatonic != null && belongs(n.pitch)) return n;
    }
    return null;
  }

  // The colour of its notes: the pedal of the hi-hat is played by the foot.
  final multiVoice = spansMultipleVoices(data.notes);

  return DrumStaff(
    names: [
      for (final lane in data.drumLanes)
        if (firstOf(lane.gmNumbers.contains) case final note?)
          (
            label: kitPieceLabel(l10n, lane),
            diatonic: note.diatonic!,
            foot: isFootNote(note, multiVoice: multiVoice),
          ),
      if (firstOf(kKickGmNumbers.contains) case final note?)
        (label: l10n.kitPieceKick, diatonic: note.diatonic!, foot: true),
    ],
    and: l10n.drumCountAnd,
    beatMs: 60000 / data.bpm,
    compact: compact,
  );
}
