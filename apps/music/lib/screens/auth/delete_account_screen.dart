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

import '../../components/buttons.dart';
import '../../components/form_dialog.dart';
import '../../components/labelled_field.dart';
import '../../components/message_dialog.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../services/account_service.dart';
import '../../services/oidc_token_source.dart';
import '../../state/account_deletion.dart';
import '../../state/account_deletion_state.dart';
import '../../state/connected_accounts_notifier.dart';
import '../../theme/cymbra_metrics.dart';
import '../../theme/cymbra_type.dart';
import '../account/connected_accounts_screen.dart' show providerName;
import 'auth_messages.dart';

/// Opens the confirmation that deletes the account.
Future<void> showDeleteAccountDialog(BuildContext context, WidgetRef ref) {
  // How the player proves who they are depends on this list.
  if (ref.read(connectedAccountsNotifierProvider).identities.hasError) {
    ref.read(connectedAccountsNotifierProvider.notifier).load();
  }
  return showCymbraDialog<void>(
    context,
    builder: (_) => const DeleteAccountDialog(),
  );
}

/// Deletes the account behind two gates (spec: "Account deletion"): what is
/// lost is confirmed first, then the player proves who they are, with their
/// password or by signing in again.
///
/// Closing it after a success is the business of whoever watches the session.
///
/// Drawings: `Refonte-supprimer-compte-*`,
/// `Refonte-supprimer-compte-mot-de-passe-*`.
class DeleteAccountDialog extends ConsumerStatefulWidget {
  const DeleteAccountDialog({super.key});

  @override
  ConsumerState<DeleteAccountDialog> createState() =>
      _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends ConsumerState<DeleteAccountDialog> {
  final _password = TextEditingController();

  /// The way to sign in the player chose. Null: the first one.
  String? _chosen;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final accounts = ref.watch(connectedAccountsNotifierProvider);
    final deletion = ref.watch(accountDeletionProvider);
    final usable = deletionIdentities(
      accounts,
      ref.watch(oidcTokenSourceProvider),
    );
    final identity =
        usable.where((i) => i.provider == _chosen).firstOrNull ??
        usable.firstOrNull;
    final running = deletion is AccountDeletionRunning;
    final withPassword = identity?.provider == LinkedIdentity.providerLocal;
    final notifier = ref.read(accountDeletionProvider.notifier);
    void choose(LinkedIdentity other) {
      notifier.reset();
      setState(() => _chosen = other.provider);
    }

    return PopScope(
      // A deletion under way cannot be called back by closing the window.
      canPop: !running,
      child: FormDialog(
        title: l10n.deleteAccountTitle,
        text: l10n.deleteAccountBody,
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            switch (identity) {
              // None of the linked ways works here: say what does.
              null when accounts.items.isNotEmpty => _Note(
                l10n.deleteAccountElsewhere(
                  providerName(l10n, accounts.items.first.provider),
                ),
              ),
              null => const SizedBox.shrink(),
              _ when withPassword => Padding(
                padding: context.metrics.compact
                    ? const EdgeInsets.only(top: 6, bottom: 10)
                    : const EdgeInsets.only(top: 12, bottom: 16),
                child: LabelledField(
                  fieldKey: const Key('delete-password'),
                  label: l10n.deleteAccountPassword,
                  controller: _password,
                  obscure: true,
                  enabled: !running,
                  autofillHints: const [AutofillHints.password],
                  textInputAction: TextInputAction.done,
                ),
              ),
              _ => _Note(
                l10n.deleteAccountReauth(providerName(l10n, identity.provider)),
              ),
            },
            // A forgotten password does not keep the account from being deleted.
            for (final other in usable)
              if (other != identity)
                TextButton(
                  key: Key('delete-use-${other.provider}'),
                  onPressed: running ? null : () => choose(other),
                  child: Text(
                    other.provider == LinkedIdentity.providerLocal
                        ? l10n.deleteAccountUsePassword
                        : l10n.deleteAccountUse(
                            providerName(l10n, other.provider),
                          ),
                  ),
                ),
          ],
        ),
        error: switch (deletion) {
          AccountDeletionFailed(:final cause) => authErrorMessage(
            l10n,
            cause,
            fallback: l10n.deleteAccountFailed,
          ),
          _ when accounts.identities.hasError => l10n.connectedAccountsError,
          _ => null,
        },
        actions: [
          OutlinedButton(
            key: const Key('delete-keep'),
            onPressed: running ? null : () => Navigator.pop(context),
            child: Text(l10n.deleteAccountKeep),
          ),
          ListenableBuilder(
            listenable: _password,
            builder: (_, _) => DangerButton(
              key: const Key('delete-confirm'),
              label: l10n.settingsDeleteAccount,
              onPressed:
                  running ||
                      identity == null ||
                      (withPassword && _password.text.isEmpty)
                  ? null
                  : () => notifier.delete(identity, password: _password.text),
            ),
          ),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return Padding(
      padding: compact
          ? const EdgeInsets.only(bottom: 14)
          : const EdgeInsets.only(top: Gaps.md),
      child: Text(
        text,
        style: context.type.text(
          compact ? TextSize.s15 : TextSize.s18,
          weight: FontWeight.w600,
          height: compact ? 1.4 : 1.5,
        ),
      ),
    );
  }
}
