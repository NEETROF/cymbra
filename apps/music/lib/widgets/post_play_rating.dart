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

import '../components/buttons.dart';
import '../components/panel.dart';
import '../components/star_rating.dart';
import '../l10n/gen/app_localizations.dart';
import '../layout/device_class.dart';
import '../state/post_play_rating_core.dart';
import '../state/post_play_rating_notifier.dart';
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_type.dart';
import '../theme/redesign_theme.dart';
import 'app_snackbar.dart';

/// "Do you like this score?" with five stars, on the end-of-piece screen of a
/// large format (change: add-post-play-rating). It stays once answered, to say
/// thank you.
///
/// The caller mounts it when `postPlayRatingEligibleProvider` says so, and keeps
/// it.
class PostPlayRatingRow extends ConsumerWidget {
  const PostPlayRatingRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final data = ref.watch(postPlayRatingProvider).valueOrNull;
    final given = data != null && !data.failed ? data.submittedStars : null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            given != null && data!.rated == RatedState.rated
                ? _thanks(l10n, data.pointsAwarded)
                : l10n.postPlayRatingPrompt,
            style: context.type.text(
              context.metrics.compact ? TextSize.s14 : TextSize.s16,
              weight: FontWeight.w600,
            ),
          ),
        ),
        SizedBox(height: context.metrics.compact ? 0 : 4),
        // The stars, not their touch area, line up with the text.
        Transform.translate(
          offset: const Offset(-10, 0),
          child: StarRating(
            value: given ?? 0,
            labelOf: l10n.postPlayRatingStarTooltip,
            onSelected: given != null
                ? null
                : (stars) => unawaited(
                    ref.read(postPlayRatingProvider.notifier).submit(stars),
                  ),
          ),
        ),
      ],
    );
  }
}

String _thanks(AppLocalizations l10n, int points) => points > 0
    ? l10n.postPlayRatingThanksPoints(points)
    : l10n.postPlayRatingThanks;

/// The same question in a window, on a phone: its end-of-piece screen has no
/// room for the stars.
Future<void> showPostPlayRating(BuildContext context) => showDialog<void>(
  context: context,
  builder: (_) => const RedesignTheme(child: _RatingWindow()),
);

class _RatingWindow extends ConsumerStatefulWidget {
  const _RatingWindow();

  @override
  ConsumerState<_RatingWindow> createState() => _RatingWindowState();
}

class _RatingWindowState extends ConsumerState<_RatingWindow> {
  int _stars = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rating = ref.read(postPlayRatingProvider.notifier);
    return Dialog(
      key: const Key('post-play-rating-window'),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 10, 8, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.postPlayRatingPrompt,
                      style: context.type.title(TitleSize.s22),
                    ),
                  ),
                  // Closing says nothing about the piece: it is asked again.
                  IconButton(
                    tooltip: MaterialLocalizations.of(
                      context,
                    ).closeButtonTooltip,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              Text(
                l10n.postPlayRatingHelp,
                style: context.type.muted(TextSize.s15),
              ),
              const SizedBox(height: 12),
              Transform.translate(
                offset: const Offset(-8, 0),
                child: StarRating(
                  value: _stars,
                  starSize: 38,
                  labelOf: l10n.postPlayRatingStarTooltip,
                  onSelected: (stars) => setState(() => _stars = stars),
                ),
              ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.only(right: 14),
                child: ButtonScale(
                  size: ButtonSize.large,
                  child: OverflowBar(
                    alignment: MainAxisAlignment.end,
                    overflowAlignment: OverflowBarAlignment.end,
                    spacing: Gaps.md,
                    overflowSpacing: Gaps.sm,
                    children: [
                      WideButton(
                        width: 160,
                        child: OutlinedButton(
                          key: const Key('post-play-rating-skip'),
                          onPressed: () {
                            final id = ref
                                .read(postPlayRatingProvider)
                                .valueOrNull
                                ?.catalogId;
                            if (id != null) unawaited(rating.decline(id));
                            Navigator.of(context).pop();
                          },
                          child: Text(l10n.postPlayRatingLater),
                        ),
                      ),
                      FilledButton(
                        onPressed: _stars == 0
                            ? null
                            : () {
                                unawaited(rating.submit(_stars));
                                Navigator.of(context).pop();
                              },
                        child: Text(l10n.postPlayRatingSend),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Says how the rating went where nothing else on screen can: a failure, and on
/// a phone the thanks, its window being closed by then. Mounted once, near the
/// root, so it outlives the player.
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
      // The ROOT overlay: the confirmation has to outlive the player's route.
      final overlay = Overlay.of(context, rootOverlay: true);
      if (after.failed && !(before?.failed ?? false)) {
        showAppToast(overlay, l10n.postPlayRatingFailed);
      } else if (after.rated == RatedState.rated &&
          before?.rated != RatedState.rated &&
          context.isPhoneLayout) {
        showAppToast(overlay, _thanks(l10n, after.pointsAwarded));
      }
    });
    return child;
  }
}
