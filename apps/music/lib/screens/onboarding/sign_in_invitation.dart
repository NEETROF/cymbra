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

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../components/brand_panel.dart';
import '../../components/first_score_panel.dart';
import '../../components/form_window.dart';
import '../../components/message_dialog.dart' show showCymbraDialog;
import '../../l10n/gen/app_localizations.dart';
import '../../state/score_catalog.dart';
import '../../state/session_notifier.dart';
import '../../theme/cymbra_metrics.dart';
import '../../theme/redesign_theme.dart';
import '../auth/auth_choice_page.dart';
import '../auth/auth_scaffold.dart';

export '../auth/auth_scaffold.dart' show signInInvitationRouteName;

/// What the user gains by signing in, for the action they just reached. The
/// invitation always names one of these — never a bare "sign in" wall (D3).
enum SignInBenefit {
  /// Saving scores to a personal library.
  saveLibrary,

  /// Appearing on the leaderboards.
  leaderboards,

  /// Making a curator profile public.
  goPublic,

  /// Keeping progress and library after the no-account try.
  keepProgress,
}

/// The localized benefit line shown in the invitation.
String signInBenefitMessage(AppLocalizations l10n, SignInBenefit benefit) =>
    switch (benefit) {
      SignInBenefit.saveLibrary => l10n.signInInviteBenefitLibrary,
      SignInBenefit.leaderboards => l10n.signInInviteBenefitLeaderboards,
      SignInBenefit.goPublic => l10n.signInInviteBenefitPublic,
      SignInBenefit.keepProgress => l10n.signInInviteBenefitProgress,
    };

/// Invites sign-in for an account-gated [benefit] and reports whether the caller
/// may now proceed (D3).
///
/// - Already signed in → `true` immediately, no interruption.
/// - Declined → `false`; the caller does nothing and the user stays exactly
///   where they were (never a dead end).
/// - Accepted → the sign-in surface is pushed; once the session resolves the
///   route pops and this returns `true`, so the caller **resumes** the action
///   the user originally intended.
///
/// Drawings: `Refonte-connexion-proposee-*`.
Future<bool> inviteSignIn(
  BuildContext context,
  WidgetRef ref,
  SignInBenefit benefit,
) async {
  if (ref.read(canUseOnlineServicesProvider)) return true;
  final l10n = AppLocalizations.of(context);
  final accepted = await showCymbraDialog<bool>(
    context,
    builder: (dialogContext) => RedesignTheme(
      child: FormWindow(
        key: const Key('sign-in-invitation'),
        title: l10n.signInInviteTitle,
        text: signInBenefitMessage(l10n, benefit),
        width: 620,
        phoneWidth: 540,
        closable: false,
        actions: [
          OutlinedButton(
            key: const Key('sign-in-invitation-decline'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.signInInviteDecline),
          ),
          FilledButton(
            key: const Key('sign-in-invitation-accept'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.signInInviteAccept),
          ),
        ],
      ),
    ),
  );
  if (accepted != true || !context.mounted) return false;
  return openSignIn(context, ref, benefit);
}

/// Opens the sign-in surface at once, for someone who asked for it: to get
/// [benefit], or because they already have an account. Reports whether they
/// signed in.
Future<bool> openSignIn(
  BuildContext context,
  WidgetRef ref, [
  SignInBenefit? benefit,
]) => _openInvitation(
  context,
  ref,
  (_) => SignInInvitationScreen(benefit: benefit),
);

/// Offers an account once, after the first finished run (spec
/// `music-first-launch`): the score just made, and what an account changes for
/// the next ones. Reports whether the player signed in.
Future<bool> inviteAfterFirstRun(
  BuildContext context,
  WidgetRef ref, {
  required CatalogEntry entry,
  required double score,
}) async {
  if (ref.read(canUseOnlineServicesProvider)) return true;
  return _openInvitation(
    context,
    ref,
    (_) => FirstRunInvitationScreen(entry: entry, score: score),
  );
}

Future<bool> _openInvitation(
  BuildContext context,
  WidgetRef ref,
  WidgetBuilder builder,
) async {
  final container = ProviderScope.containerOf(context, listen: false);
  // Over the whole window, without the rail, as drawn — and above the areas,
  // whose navigator goes away while the session is being replaced.
  await Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      settings: const RouteSettings(name: signInInvitationRouteName),
      builder: builder,
    ),
  );
  return container.read(canUseOnlineServicesProvider);
}

/// The sign-in surface reached from a contextual invitation. Unlike the launch
/// entry screen it is a **pushed** route: completing sign-in pops back to the
/// action the user was trying to perform instead of restarting at the app root.
///
/// Drawings: `Refonte-connexion-texte-*`, with the cross of
/// `Refonte-invitation-*`.
class SignInInvitationScreen extends StatelessWidget {
  const SignInInvitationScreen({this.benefit, super.key});

  /// What the player was about to do; `null` when they only want to sign in.
  final SignInBenefit? benefit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _ResumeOnSignedIn(
      child: AuthChoicePage(
        keyPrefix: 'invite',
        panel: const BrandPanel(),
        corner: const _Close(),
        title: benefit == null ? l10n.entryTitle : l10n.signInInviteTitle,
        text: switch (benefit) {
          final benefit? => signInBenefitMessage(l10n, benefit),
          null when context.metrics.compact => l10n.entryTextShort,
          null => l10n.entryText,
        },
        wayOut: l10n.signInInviteDecline,
        onWayOut: () async => Navigator.of(context).pop(),
      ),
    );
  }
}

/// The invitation after the first finished run.
///
/// Drawings: `Refonte-invitation-*`, `Refonte-batterie-invitation-*`.
class FirstRunInvitationScreen extends StatelessWidget {
  const FirstRunInvitationScreen({
    required this.entry,
    required this.score,
    super.key,
  });

  final CatalogEntry entry;

  /// From 0 to 100.
  final double score;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _ResumeOnSignedIn(
      child: AuthChoicePage(
        keyPrefix: 'invite',
        largeTitle: true,
        panel: FirstScorePanel(
          title: entry.displayTitle(l10n),
          score: score,
          drums: entry.instrument == ScoreInstrument.percussion,
          openingNotes: entry.openingNotes,
        ),
        corner: const _Close(),
        title: l10n.firstRunInviteTitle,
        text: l10n.firstRunInviteText,
        wayOut: l10n.signInInviteDecline,
        onWayOut: () async => Navigator.of(context).pop(),
        note: l10n.firstRunInviteNote,
      ),
    );
  }
}

class _Close extends StatelessWidget {
  const _Close();

  @override
  Widget build(BuildContext context) => IconButton(
    key: const Key('invite-close'),
    onPressed: () => Navigator.of(context).pop(),
    icon: Icon(Icons.close, size: context.metrics.compact ? 24 : 28),
    tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
  );
}

/// Dedicated listener (CLAUDE.md rule): when the session becomes usable online,
/// unwind back to the screen that asked for sign-in so the intended action can
/// resume. Popping is scoped to [signInInvitationRouteName], so any sub-screen
/// pushed above the invitation (verification, sign-up) is unwound with it.
class _ResumeOnSignedIn extends ConsumerWidget {
  const _ResumeOnSignedIn({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(canUseOnlineServicesProvider, (_, signedIn) {
      if (!signedIn) return;
      final navigator = Navigator.of(context);
      navigator.popUntil(
        (route) =>
            route.settings.name == signInInvitationRouteName || route.isFirst,
      );
      if (navigator.canPop()) navigator.pop();
    });
    return child;
  }
}
