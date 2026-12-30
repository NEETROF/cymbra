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
import '../state/practice_places.dart';
import 'kit_parts.dart';

/// What a run of [part] played, or left out of the kit.
String runPartName(AppLocalizations l10n, RunPart part) {
  if (part.hand case final hand?) return l10n.summaryHands(hand);
  if (part.muted.length != 1) return l10n.partWithoutMany(part.muted.length);
  final piece = kitPieceInSentence(l10n, part.muted.single);
  return l10n.partWithout(piece.gender, piece.name);
}
