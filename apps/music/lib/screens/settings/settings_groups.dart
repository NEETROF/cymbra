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

import '../../components/invitation_card.dart';
import '../../components/list_card.dart';
import '../../components/quiet_buttons.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../services/account_service.dart';
import '../../services/app_platform.dart';
import '../../services/legal_links.dart';
import '../../services/update/desktop_update_service.dart';
import '../../state/app_language.dart';
import '../../state/app_locale.dart';
import '../../state/app_theme_choice.dart';
import '../../state/connected_accounts_notifier.dart';
import '../../state/connected_accounts_state.dart';
import '../../state/music_data_erasure.dart';
import '../../state/profile_notifier.dart';
import '../../state/session_notifier.dart';
import '../../state/sign_out.dart';
import '../../state/update_notifier.dart';
import '../../state/usage_consent.dart';
import '../../theme/cymbra_metrics.dart';
import '../../widgets/update_prompt.dart';
import '../account/connected_accounts_screen.dart';
import '../account/set_password_screen.dart';
import '../auth/delete_account_screen.dart';
import '../credits_screen.dart';
import '../help_screen.dart';
import '../onboarding/sign_in_invitation.dart';
import 'account_dialogs.dart';

/// The groups of the settings, in the order of the page.
enum SettingsGroup {
  appearance(Icons.palette, AppearanceGroup(), forGuests: true),
  account(Icons.person, AccountGroup()),
  privacy(Icons.shield, PrivacyGroup()),
  about(Icons.info, AboutGroup(), forGuests: true);

  const SettingsGroup(this.icon, this.content, {this.forGuests = false});

  final IconData icon;
  final Widget content;
  final bool forGuests;

  String label(AppLocalizations l10n) => switch (this) {
    appearance => l10n.settingsAppearance,
    account => l10n.settingsAccount,
    privacy => l10n.settingsPrivacy,
    about => l10n.settingsAbout,
  };
}

/// The card of a group. On a phone the list beside it already names it.
class _GroupCard extends StatelessWidget {
  const _GroupCard(this.group, {required this.children});

  final SettingsGroup group;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ListCard(
    title: context.metrics.compact
        ? null
        : group.label(AppLocalizations.of(context)),
    children: children,
  );
}

/// The theme and the language.
class AppearanceGroup extends ConsumerWidget {
  const AppearanceGroup({super.key});

  // French first, as drawn.
  static const _languages = [
    AppLanguage.fr,
    AppLanguage.en,
    AppLanguage.es,
    AppLanguage.it,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return _GroupCard(
      SettingsGroup.appearance,
      children: [
        ListChoiceRow(
          key: const Key('settings-theme'),
          label: l10n.settingsTheme,
          values: AppThemeChoice.values,
          selected: ref.watch(appThemeChoiceNotifierProvider),
          labelOf: (choice) => switch (choice) {
            AppThemeChoice.device => l10n.settingsThemeDevice,
            AppThemeChoice.light => l10n.settingsThemeLight,
            AppThemeChoice.dark => l10n.settingsThemeDark,
          },
          onSelected: ref.read(appThemeChoiceNotifierProvider.notifier).select,
        ),
        ListChoiceRow(
          key: const Key('settings-language'),
          label: l10n.settingsCategoryLanguage,
          values: _languages,
          selected: AppLanguage.fromCode(
            ref.watch(appLocaleProvider).languageCode,
          ),
          // Each one in its own language, so that it can be found from any.
          labelOf: (language) => switch (language) {
            AppLanguage.fr => 'Français',
            AppLanguage.es => 'Español',
            AppLanguage.it => 'Italiano',
            _ => 'English',
          },
          onSelected: (language) {
            if (language == null) return;
            ref.read(appLocaleProvider.notifier).select(language);
          },
        ),
      ],
    );
  }
}

/// The ways to sign in, the password and signing out.
class AccountGroup extends ConsumerWidget {
  const AccountGroup({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final accounts = ref.watch(connectedAccountsNotifierProvider);
    final known = accounts.identities.hasValue;
    return _GroupCard(
      SettingsGroup.account,
      children: [
        ListRow(
          key: const Key('settings-connections'),
          icon: Icons.link,
          label: l10n.settingsSignInMethods,
          value: known
              ? [
                  for (final identity in accounts.items)
                    providerName(l10n, identity.provider, short: true),
                ].join(', ')
              : null,
          trailing: Icons.chevron_right,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const ConnectedAccountsScreen(),
            ),
          ),
        ),
        ListRow(
          key: const Key('settings-password'),
          icon: Icons.key,
          label: accounts.hasLocal
              ? l10n.settingsChangePassword
              : l10n.settingsAddPassword,
          trailing: Icons.chevron_right,
          // Without the list, nothing says whether there is a password yet.
          enabled: known,
          onTap: () => _openPassword(context, ref, accounts),
        ),
        ListRow(
          key: const Key('settings-signout'),
          icon: Icons.logout,
          label: l10n.accountSignOut,
          onTap: () => ref.read(signOutProvider.notifier).ask(),
        ),
        ListRow(
          key: const Key('settings-signout-all'),
          icon: Icons.devices,
          label: l10n.settingsSignOutEverywhere,
          trailing: Icons.chevron_right,
          onTap: () => showSignOutEverywhereDialog(context, ref),
        ),
      ],
    );
  }

  void _openPassword(
    BuildContext context,
    WidgetRef ref,
    ConnectedAccountsState accounts,
  ) {
    final local = accounts.items
        .where((i) => i.provider == LinkedIdentity.providerLocal)
        .firstOrNull;
    unawaited(
      local == null
          ? openSetPassword(context, ref)
          // The subject of a local identity is its address.
          : changePassword(context, ref, email: local.subject),
    );
  }
}

/// Who sees the profile, and what the app reports.
class PrivacyGroup extends ConsumerWidget {
  const PrivacyGroup({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final userId = ref.watch(currentUserIdProvider);
    final visibility = userId == null
        ? null
        : ref.watch(playerProfileProvider(userId)).valueOrNull?.visibility;
    final changing = ref.watch(profileVisibilityControllerProvider).isLoading;
    return _GroupCard(
      SettingsGroup.privacy,
      children: [
        ListSwitchRow(
          key: const Key('settings-public-profile'),
          label: l10n.settingsPublicProfile,
          hint: l10n.settingsPublicProfileHint,
          // On only once the server says so.
          value: visibility == 'public',
          onChanged: visibility == null || changing
              ? null
              : (public) => ref
                    .read(profileVisibilityControllerProvider.notifier)
                    .setVisibility(public ? 'public' : 'private'),
        ),
        ListSwitchRow(
          key: const Key('settings-usage'),
          label: l10n.settingsUsageStats,
          hint: l10n.settingsUsageStatsHint,
          value: ref.watch(usageConsentProvider),
          onChanged: ref.read(usageConsentProvider.notifier).set,
        ),
      ],
    );
  }
}

/// Help, the legal pages, the credits and the version.
class AboutGroup extends ConsumerWidget {
  const AboutGroup({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final links = legalLinksFor(ref.watch(appLocaleProvider).languageCode);
    final launcher = ref.watch(legalLinkLauncherProvider);
    return _GroupCard(
      SettingsGroup.about,
      children: [
        ListRow(
          key: const Key('settings-help'),
          icon: Icons.help_outline,
          label: l10n.settingsHelp,
          trailing: Icons.chevron_right,
          onTap: () => openHelp(context),
        ),
        ListRow(
          key: const Key('settings-terms'),
          icon: Icons.description,
          label: l10n.legalTerms,
          trailing: Icons.open_in_new,
          onTap: () => launcher.open(links.terms),
        ),
        ListRow(
          key: const Key('settings-privacy-policy'),
          icon: Icons.privacy_tip,
          label: l10n.legalPrivacy,
          trailing: Icons.open_in_new,
          onTap: () => launcher.open(links.privacy),
        ),
        ListRow(
          key: const Key('settings-credits'),
          icon: Icons.article,
          label: l10n.creditsTitle,
          trailing: Icons.chevron_right,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const CreditsScreen()),
          ),
        ),
        const _VersionRow(),
      ],
    );
  }
}

/// The version of the app. Where the app updates itself (Linux), the line also
/// looks for a new one, and says what it found.
class _VersionRow extends ConsumerWidget {
  const _VersionRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final version = ref.watch(currentAppVersionProvider).valueOrNull?.display;
    final updates =
        ref.watch(appPlatformProvider).selfUpdates &&
        ref.watch(desktopUpdateEnabledProvider);
    if (!updates) {
      return ListRow(
        key: const Key('settings-version'),
        icon: Icons.info,
        label: l10n.settingsVersion,
        value: version ?? '—',
      );
    }
    final state = ref.watch(updateProvider);
    return ListRow(
      key: const Key('settings-version'),
      icon: Icons.info,
      label: l10n.updateCheckAction,
      value: updateStatus(l10n, state, version),
      trailing: Icons.chevron_right,
      enabled: !state.isBusy,
      onTap: () => ref.read(updateProvider.notifier).checkNow(),
    );
  }
}

/// The two deletions, apart from the groups: they are not settings. The one
/// that keeps the account comes first.
///
/// Drawings: `Refonte-reglages-app-*`, `Refonte-reglages-compte-*`.
class DataDeletions extends ConsumerWidget {
  const DataDeletions({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final lines = [
      QuietDangerButton(
        key: const Key('settings-erase-music'),
        label: l10n.settingsEraseMusicData,
        icon: Icons.cleaning_services,
        onPressed: ref.watch(musicDataErasureProvider) == MusicErasure.running
            ? null
            : () => showEraseMusicDataDialog(context, ref),
      ),
      QuietDangerButton(
        key: const Key('settings-delete'),
        label: l10n.settingsDeleteAccount,
        icon: Icons.delete_outline,
        onPressed: () => showDeleteAccountDialog(context, ref),
      ),
    ];
    // Every 48 on a phone and a computer, 56 on a tablet.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: context.byFormat(phone: Gaps.xs, tablet: Gaps.xs, desktop: 0),
      children: [
        for (final line in lines)
          SizedBox(
            height: context.byFormat(phone: null, tablet: null, desktop: 48),
            child: line,
          ),
      ],
    );
  }
}

/// What a guest gains with an account.
class GuestInvitation extends ConsumerWidget {
  const GuestInvitation({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return InvitationCard(
      title: l10n.settingsGuestTitle,
      text: l10n.settingsGuestBody,
      action: FilledButton(
        key: const Key('settings-signin'),
        // Signing in starts the menu again: the guest lands on an area, not here.
        onPressed: () =>
            unawaited(inviteSignIn(context, ref, SignInBenefit.keepProgress)),
        child: Text(l10n.signIn),
      ),
    );
  }
}
