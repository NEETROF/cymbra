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
import 'package:intl/intl.dart' show DateFormat;

import '../../components/list_card.dart';
import '../../components/page_frame.dart';
import '../../components/provider_mark.dart';
import '../../components/quiet_buttons.dart';
import '../../components/state_panels.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../services/account_service.dart';
import '../../services/oidc_token_source.dart';
import '../../state/connected_accounts_notifier.dart';
import '../../state/connected_accounts_state.dart';
import '../../theme/cymbra_metrics.dart';
import '../../theme/cymbra_type.dart';
import '../../theme/redesign_theme.dart';
import '../../widgets/app_snackbar.dart';
import '../auth/auth_messages.dart';
import '../settings/account_dialogs.dart';
import 'set_password_screen.dart';

/// The name of a way to sign in. [short] in a list of several.
String providerName(
  AppLocalizations l10n,
  String provider, {
  bool short = false,
}) => switch (provider) {
  LinkedIdentity.providerGoogle => l10n.providerGoogle,
  LinkedIdentity.providerApple => l10n.providerApple,
  _ => short ? l10n.fieldEmail : l10n.providerEmailPassword,
};

/// The ways to sign in to the account: link one, or take one away (change:
/// add-account-identity-linking). The last one stays.
///
/// Drawings: `Refonte-connexions-*`, `Refonte-connexions-retirer-*`.
class ConnectedAccountsScreen extends ConsumerWidget {
  const ConnectedAccountsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(connectedAccountsNotifierProvider);
    return RedesignTheme(
      child: PageFrame(
        title: l10n.settingsSignInMethods,
        child: ConnectedAccountsActionListener(
          child: Align(
            alignment: Alignment.topLeft,
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: Gaps.xxl),
              child: Builder(
                builder: (context) => ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: context.metrics.compact ? double.infinity : 760,
                  ),
                  child: state.identities.when(
                    // An action reads the list again: it stays in view.
                    skipLoadingOnReload: true,
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (_, _) => NoticeBanner(
                      icon: Icons.cloud_off,
                      title: l10n.settingsSignInMethods,
                      text: l10n.connectedAccountsError,
                      action: OutlinedButton(
                        onPressed: ref
                            .read(connectedAccountsNotifierProvider.notifier)
                            .load,
                        child: Text(l10n.retry),
                      ),
                    ),
                    data: (_) => _Methods(state: state),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tells how each action of the page ended, once per action. The page to add a
/// password tells its own.
class ConnectedAccountsActionListener extends ConsumerWidget {
  const ConnectedAccountsActionListener({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(connectedAccountsNotifierProvider.select((s) => s.actionSeq), (
      previous,
      next,
    ) {
      if (previous == null || next == previous) return;
      final state = ref.read(connectedAccountsNotifierProvider);
      final action = state.lastAction;
      if (action == null || action == ConnectedAccountsAction.setPassword) {
        return;
      }
      if (state.actionError case final error?) {
        showAppSnackBar(
          ScaffoldMessenger.of(context),
          linkErrorMessage(AppLocalizations.of(context), error, action),
        );
      }
      // A success shows on the row itself.
    });
    return child;
  }
}

class _Methods extends ConsumerWidget {
  const _Methods({required this.state});

  final ConnectedAccountsState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final oidc = ref.watch(oidcTokenSourceProvider);
    final notifier = ref.read(connectedAccountsNotifierProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListCard(
          edge: 0,
          children: [
            // A method this device cannot open is listed only when linked.
            if (state.hasGoogle || oidc.googleAvailable)
              _MethodRow(
                provider: LinkedIdentity.providerGoogle,
                mark: const ProviderMark.google(size: 28),
                state: state,
                onLink: notifier.linkGoogle,
              ),
            if (state.hasApple || oidc.appleAvailable)
              _MethodRow(
                provider: LinkedIdentity.providerApple,
                mark: ProviderMark.icon(Icons.apple, size: compact ? 26 : 32),
                state: state,
                onLink: notifier.linkApple,
              ),
            _MethodRow(
              provider: LinkedIdentity.providerLocal,
              mark: ProviderMark.icon(
                Icons.mail_outline,
                size: compact ? 24 : 30,
              ),
              state: state,
              onLink: () => unawaited(openSetPassword(context, ref)),
            ),
          ],
        ),
        if (state.items.isNotEmpty)
          ListNote(
            state.isLastIdentity
                ? l10n.signInMethodsAdvice(
                    providerName(l10n, state.items.first.provider),
                  )
                : l10n.signInMethodsSame,
            size: compact ? TextSize.s14 : TextSize.s17,
            above: compact ? null : 24,
          ),
      ],
    );
  }
}

class _MethodRow extends ConsumerWidget {
  const _MethodRow({
    required this.provider,
    required this.mark,
    required this.state,
    required this.onLink,
  });

  final String provider;
  final Widget mark;
  final ConnectedAccountsState state;
  final VoidCallback onLink;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final name = providerName(l10n, provider);
    final identity = state.items
        .where((i) => i.provider == provider)
        .firstOrNull;
    if (identity == null) {
      final label = provider == LinkedIdentity.providerLocal
          ? l10n.signInMethodAdd
          : l10n.signInMethodLink;
      return ListActionRow(
        key: Key('method-$provider'),
        mark: mark,
        name: name,
        state: l10n.signInMethodNotLinked,
        action: RowButton(
          key: Key('link-$provider'),
          label: label,
          semanticLabel: l10n.signInMethodAction(label, name),
          onPressed: state.busy ? null : onLink,
        ),
      );
    }
    return ListActionRow(
      key: Key('method-$provider'),
      mark: mark,
      name: name,
      state: l10n.signInMethodLinkedOn(
        DateFormat.yMMMMd(l10n.localeName).format(identity.linkedAt.toLocal()),
      ),
      action: state.isLastIdentity
          ? ListRowRemark(l10n.signInMethodOnly)
          : RowButton(
              key: Key('unlink-$provider'),
              label: l10n.identityRemove,
              semanticLabel: l10n.signInMethodRemoveConfirm(name),
              outlined: true,
              onPressed: state.busy
                  ? null
                  : () => _confirmUnlink(context, ref, identity),
            ),
    );
  }

  Future<void> _confirmUnlink(
    BuildContext context,
    WidgetRef ref,
    LinkedIdentity identity,
  ) async {
    final l10n = AppLocalizations.of(context);
    final name = providerName(l10n, provider);
    final other = state.items.firstWhere(
      (i) => i.provider != provider,
      orElse: () => identity,
    );
    final confirmed = await confirmAction(
      context,
      title: l10n.signInMethodRemoveTitle(name),
      text: l10n.signInMethodRemoveBody(
        name,
        providerName(l10n, other.provider),
      ),
      confirm: l10n.signInMethodRemoveConfirm(name),
    );
    if (!confirmed || !context.mounted) return;
    await ref
        .read(connectedAccountsNotifierProvider.notifier)
        .unlink(provider: identity.provider, subject: identity.subject);
  }
}
