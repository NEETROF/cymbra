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

import '../../l10n/gen/app_localizations.dart';
import '../../state/session_notifier.dart';
import '../../state/session_state.dart';
import '../../widgets/curator_chip.dart';
import '../onboarding/sign_in_invitation.dart';
import '../profile_screen.dart';
import '../settings_screen.dart';

/// App-bar account control: signing in for a guest, the profile for a
/// signed-in player, and the settings for both.
///
/// Transitional (change: restyle-music-app): the rail replaces it. Everything
/// else it used to offer is in [SettingsScreen].
class AccountMenu extends ConsumerWidget {
  const AccountMenu({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return switch (ref.watch(sessionNotifierProvider)) {
      // Signing in stays one tap away. The guest comes back to the screen they
      // were on (change: open-app-without-sign-in-wall).
      SessionGuest() => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextButton.icon(
            key: const Key('account-signin'),
            onPressed: () => unawaited(
              inviteSignIn(context, ref, SignInBenefit.keepProgress),
            ),
            icon: const Icon(Icons.login),
            label: Text(l10n.signIn),
          ),
          IconButton(
            key: const Key('account-settings'),
            icon: const Icon(Icons.settings_outlined),
            tooltip: l10n.settingsTitle,
            onPressed: () => openSettings(context),
          ),
        ],
      ),
      SessionAuthenticated(:final account) => PopupMenuButton<VoidCallback>(
        key: const Key('account-menu'),
        // The curator standing pill IS the account control (change: add-
        // curation-rewards).
        tooltip: l10n.curatorEntryTooltip,
        onSelected: (open) => open(),
        itemBuilder: (_) => [
          if (account?.handle case final handle?)
            PopupMenuItem(enabled: false, child: Text('@$handle')),
          PopupMenuItem(
            key: const Key('account-profile'),
            value: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ProfileScreen()),
            ),
            child: Text(l10n.accountProfile),
          ),
          PopupMenuItem(
            key: const Key('account-settings'),
            value: () => openSettings(context),
            child: Text(l10n.settingsTitle),
          ),
        ],
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: CuratorStandingPill(),
        ),
      ),
      _ => const SizedBox.shrink(),
    };
  }
}
