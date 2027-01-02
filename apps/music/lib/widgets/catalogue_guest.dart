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
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../components/account_offer.dart';
import '../components/piece_tile.dart';
import '../components/text_height.dart';
import '../l10n/gen/app_localizations.dart';
import '../layout/device_class.dart';
import '../screens/auth/email_sign_up_screen.dart';
import '../screens/open_area.dart';
import '../screens/onboarding/sign_in_invitation.dart';
import '../state/app_area.dart';
import '../state/catalog_search_notifier.dart';
import '../state/score_catalog.dart';
import '../state/session_notifier.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_type.dart';
import 'catalogue_states.dart';

/// How many piano scores the catalogue has, rounded down, for a player without
/// an account: the app asks the server nothing for them. To refresh at each
/// release (change: restyle-music-app). There are too few drum scores to say.
const int kPianoScoresRoundedDown = 1500;

/// The drawn width of the account offer beside the pieces.
const double kOfferWidth = 400;

/// The width of the account offer in a page [room] wide: the drawn one, or less
/// so that the pieces keep the larger part.
double offerWidthBeside(double room, {required bool compact}) =>
    math.min(compact ? 270 : kOfferWidth, room * (compact ? .44 : .42));

/// The catalogue without an account: the pieces included in the app, and what an
/// account adds.
///
/// Drawings: `Refonte-catalogue-sans-compte-*`,
/// `Refonte-batterie-catalogue-sans-compte-*`,
/// `Refonte-catalogue-sans-compte-petit-*`.
class CatalogueGuest extends ConsumerWidget {
  const CatalogueGuest({super.key, required this.onOpen, this.leading});

  final ValueChanged<CatalogEntry> onOpen;
  final Widget? leading;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final instrument = ref.watch(catalogInstrumentProvider);
    final entries = [
      for (final e in ref.watch(scoreCatalogProvider))
        if (isOfInstrument(e, instrument)) e,
    ];
    final drums = instrument == ScoreInstrument.percussion;
    final upright = context.isUpright;
    final gap = compact ? 12.0 : (upright ? 16.0 : 24.0);
    final end = compact ? 14.0 : 32.0;
    return LayoutBuilder(
      builder: (context, room) {
        final beside = offerWidthBeside(room.maxWidth, compact: compact);
        // With little room beside the offer, the count stands under the title.
        final under = !compact && !upright && beside < kOfferWidth;
        final title = FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            l10n.catalogueTitle,
            maxLines: 1,
            style: context.type.title(compact ? TitleSize.s26 : TitleSize.s42),
          ),
        );
        final count = Text(
          compact
              ? l10n.catalogueIncludedShort(entries.length)
              : l10n.catalogueIncluded(entries.length),
          style: context.type.muted(
            compact ? TextSize.s14 : TextSize.s16,
            weight: FontWeight.w600,
          ),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.only(right: upright ? 0 : beside + gap),
              child: Row(
                children: [
                  ?leading,
                  Expanded(
                    child: under
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [title, count],
                          )
                        : title,
                  ),
                  if (!under) count,
                ],
              ),
            ),
            SizedBox(height: compact ? 14 : (under ? 16 : 30)),
            Expanded(
              child: Flex(
                // Held upright, the offer stands under the pieces, as their
                // sheet does.
                direction: upright ? Axis.vertical : Axis.horizontal,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: gap,
                children: [
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final rows = compact ? 16.0 : 28.0;
                        final least =
                            (compact ? 56 : 120) +
                            PieceTile.wordsHeight(context);
                        return GridView.builder(
                          padding: EdgeInsets.only(bottom: end),
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                crossAxisSpacing: compact ? 10 : 18,
                                mainAxisSpacing: rows,
                                // Three rows fill the height.
                                mainAxisExtent:
                                    ((constraints.maxHeight - end - 2 * rows) /
                                            3)
                                        .clamp(least, double.infinity),
                              ),
                          itemCount: entries.length,
                          itemBuilder: (_, i) => EntryTile(
                            entry: entries[i],
                            subtitle: entries[i].level.localizedLabel(l10n),
                            onOpen: onOpen,
                          ),
                        );
                      },
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.only(bottom: end),
                    child: SizedBox(
                      width: upright ? null : beside,
                      height: upright ? heightForText(context, 416) : null,
                      child: AccountOffer(
                        drums: drums,
                        number: drums
                            ? null
                            : l10n.catalogueGuestNumber(
                                kPianoScoresRoundedDown,
                              ),
                        title: drums
                            ? l10n.catalogueGuestDrums
                            : l10n.catalogueGuestPiano,
                        text: compact
                            ? l10n.catalogueGuestScoresShort
                            : l10n.catalogueGuestScores,
                        main: FilledButton(
                          key: const Key('hub-create-account'),
                          onPressed: () => unawaited(_signUp(context, ref)),
                          child: Text(l10n.catalogueCreateAccount),
                        ),
                        quiet: TextButton(
                          key: const Key('hub-sign-in'),
                          onPressed: () => unawaited(
                            signInFromArea(
                              context,
                              ref,
                              AppArea.catalogue,
                              SignInBenefit.saveLibrary,
                            ),
                          ),
                          child: Text(l10n.catalogueHaveAccount),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  /// Over the whole window, and under the name the sign-in closes once done.
  /// The new session then opens on the catalogue.
  static Future<void> _signUp(BuildContext context, WidgetRef ref) async {
    final session = ProviderScope.containerOf(context, listen: false);
    final navigator = Navigator.of(context, rootNavigator: true);
    final wanted = ref.read(wantedAreaProvider.notifier)
      ..want(AppArea.catalogue);
    await navigator.push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: signInInvitationRouteName),
        builder: (_) => const _SignUp(),
      ),
    );
    // The page that asks for the code takes the place of this one: not a
    // refusal.
    if (!navigator.canPop() && !session.read(canUseOnlineServicesProvider)) {
      wanted.forget();
    }
  }
}

/// The sign-up, that gives way to the catalogue once the player is signed in.
class _SignUp extends ConsumerWidget {
  const _SignUp();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(canUseOnlineServicesProvider, (_, signedIn) {
      if (signedIn) Navigator.of(context).pop();
    });
    return const EmailSignUpScreen();
  }
}
