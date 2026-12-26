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

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/gen/app_localizations.dart';
import '../state/post_play_rating_core.dart';
import '../state/post_play_rating_notifier.dart';
import '../theme/cymbra_theme.dart';
import 'app_snackbar.dart';

/// The rating affordance shown after playing a piece (change:
/// add-post-play-rating-prompt): one compact row of 1–5 stars, which becomes a
/// thanks line once submitted.
///
/// Deliberately **not** gated on any listening threshold: the user has just
/// performed the piece. Only the end-of-piece summary shows it; leaving a piece
/// early asks nothing (change: remove-music-rating-deck).
///
/// Being shown costs the score nothing: only a rating or an explicit refusal (the
/// "not this one" button) retires it from future prompts, so closing a summary to
/// leave the player does not silently burn the chance to rate the piece. Callers
/// only mount it when `postPlayRatingEligibleProvider` says so.
class PostPlayRatingRow extends ConsumerWidget {
  const PostPlayRatingRow({super.key, this.onAnswered});

  /// Run once the user has **answered** — rated or refused. The summary
  /// hides the row on it. The outcome itself is confirmed by a toast, not in place, so the row
  /// never has to survive its own answer.
  final VoidCallback? onAnswered;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final data = ref.watch(postPlayRatingProvider).valueOrNull;

    final stars = [
      for (var star = 1; star <= 5; star++)
        IconButton(
          key: Key('post-play-star-$star'),
          tooltip: l10n.postPlayRatingStarTooltip(star),
          iconSize: 20,
          // IconButton reserves a 48×48 Material tap target. In the summary modal
          // that alone is taller than the whole row can afford on a phone-landscape
          // viewport, and `constraints` does NOT override it — only shrinking the
          // tap target does. 28×28 stays comfortably tappable for a star.
          style: IconButton.styleFrom(
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            minimumSize: const Size(28, 28),
            padding: EdgeInsets.zero,
          ),
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.star_border, color: CymbraColors.primary),
          onPressed: () {
            unawaited(ref.read(postPlayRatingProvider.notifier).submit(star));
            onAnswered?.call();
          },
        ),
    ];

    final label = Text(
      l10n.postPlayRatingPrompt,
      textAlign: TextAlign.center,
      style: const TextStyle(
        fontSize: 12,
        color: CymbraColors.onSurfaceVariant,
      ),
    );

    final decline = TextButton(
      key: const Key('post-play-rating-skip'),
      style: TextButton.styleFrom(
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        minimumSize: const Size(0, 28),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: () {
        final id = data?.catalogId;
        if (id != null) {
          unawaited(ref.read(postPlayRatingProvider.notifier).decline(id));
        }
        onAnswered?.call();
      },
      child: Text(l10n.postPlayRatingSkip),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      // Two tight lines, not four: the modal caps at 420 px wide, so the question
      // and the five stars cannot share a line, but the stars and the refusal
      // can. What matters is the total height: the statistics above need the
      // room on a phone-landscape viewport.
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          label,
          // Wrap, not Row: "Don't ask again" is a long label in several
          // languages, and on a narrow portrait window the stars plus the button
          // exceed the modal's inner width. Wrapping to a second line is a
          // graceful degradation; a Row would throw an overflow.
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 4,
            children: [...stars, decline],
          ),
        ],
      ),
    );
  }
}

/// Confirms the outcome of a post-play rating with a toast (change:
/// add-post-play-rating-prompt).
///
/// A dedicated listener, mounted **at the app root**, because the player can be
/// gone by the time the answer lands: rating and then leaving from the summary
/// must still confirm the outcome.
///
/// It fires on the *resolved* outcome, never on the optimistic tap: the thanks
/// waits for [RatedState.rated] — which only a successful submission produces —
/// so the user is never told "thanks" for a rating that then failed.
class PostPlayRatingToastListener extends ConsumerWidget {
  const PostPlayRatingToastListener({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(postPlayRatingProvider, (prev, next) {
      final before = prev?.valueOrNull;
      final after = next.valueOrNull;
      // `submittedStars` scopes this to an actual submission from a prompt: a
      // build that merely *reads back* an existing rating from the server leaves
      // it null, and must not congratulate anyone.
      if (after == null || after.submittedStars == null) return;
      final l10n = AppLocalizations.of(context);
      // The ROOT overlay: the summary is a dialog, which paints over a Scaffold's
      // snackbar, and the confirmation has to outlive the player's route.
      final overlay = Overlay.of(context, rootOverlay: true);
      if (after.failed && !(before?.failed ?? false)) {
        showAppToast(overlay, l10n.postPlayRatingFailed);
      } else if (after.rated == RatedState.rated &&
          before?.rated != RatedState.rated) {
        showAppToast(overlay, l10n.postPlayRatingThanks);
      }
    });
    return child;
  }
}
