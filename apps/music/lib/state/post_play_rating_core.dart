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

/// Pure decision logic for the post-play rating prompt (change:
/// add-post-play-rating-prompt). No Flutter, no Riverpod, no I/O — every rule the
/// prompt obeys is a function of plain values here, so the whole gate is
/// host-testable and the notifier stays a thin shell around it.
library;

/// How many explicitly-declined scores the device remembers. Only a bound on the
/// persisted value: if an old entry falls off, that score may be offered once more,
/// which is harmless.
const int kRatingPromptMemoryMax = 200;

/// What is known about the caller's existing rating of the score being played.
enum RatedState {
  /// Confirmed un-rated by the server → the prompt may be offered.
  notRated,

  /// Already rated (on this or any other device) → never prompt again.
  rated,

  /// Not resolved: still loading, offline, or the read failed. Fail-closed — an
  /// unknown state suppresses the prompt rather than risking a doomed submission
  /// or a second prompt for a score the user already rated elsewhere.
  unknown,
}

/// Whether to offer the rating prompt for the score just played.
///
/// Every term must hold, and an unresolved [rated] suppresses. [catalogId] is null
/// for a bundled or user-contributed score — neither is in the public catalog, so
/// neither is rateable. Only the end-of-piece summary asks, so the run has always
/// reached the end.
///
/// [declined] means the user **explicitly refused** to rate this score. Merely
/// being shown the prompt and walking away does NOT count: closing a summary to
/// leave is not a statement about the piece, so the offer stands and comes back on
/// the next run. Only a rating or an explicit refusal ends it.
bool shouldPromptRating({
  required bool signedIn,
  required String? catalogId,
  required RatedState rated,
  required bool declined,
}) {
  if (!signedIn) return false;
  if (catalogId == null) return false;
  if (rated != RatedState.notRated) return false;
  if (declined) return false;
  return true;
}

/// [declined] with [catalogId] appended as the most recent entry, de-duplicated
/// and trimmed to [max] (oldest first out).
///
/// Returns a new list; the input is not mutated. Re-declining an id already present
/// moves it to the end rather than duplicating it, so the cap counts distinct
/// scores.
List<String> rememberDeclined(
  List<String> declined,
  String catalogId, {
  int max = kRatingPromptMemoryMax,
}) {
  final next = [
    for (final id in declined)
      if (id != catalogId) id,
    catalogId,
  ];
  if (next.length <= max) return next;
  return next.sublist(next.length - max);
}
