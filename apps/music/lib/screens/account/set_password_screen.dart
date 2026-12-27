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

import '../../components/labelled_field.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../services/auth_policy.dart';
import '../../state/connected_accounts_notifier.dart';
import '../../state/connected_accounts_state.dart';
import '../../theme/cymbra_metrics.dart';
import '../../theme/cymbra_type.dart';
import '../../widgets/app_snackbar.dart';
import '../auth/auth_messages.dart';
import '../auth/auth_scaffold.dart';
import '../auth/otp_verify_screen.dart';
import '../open_area.dart';

/// Opens the page that adds a password, then reads the list of the ways to
/// sign in again: the password counts only once the code is confirmed (change:
/// verify-before-local-credential-link).
Future<void> openSetPassword(BuildContext context, WidgetRef ref) async {
  await pushFullScreen(context, const SetPasswordScreen());
  if (!context.mounted) return;
  await ref.read(connectedAccountsNotifierProvider.notifier).load();
}

/// Adds an address and a password to an account that has none (change:
/// add-account-identity-linking), then asks for the code sent to that address.
/// The player stays signed in throughout.
///
/// Drawings: `Refonte-mot-de-passe-ajouter-*`.
class SetPasswordScreen extends ConsumerStatefulWidget {
  const SetPasswordScreen({super.key});

  @override
  ConsumerState<SetPasswordScreen> createState() => _SetPasswordScreenState();
}

class _SetPasswordScreenState extends ConsumerState<SetPasswordScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _tooShort = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    final email = _email.text.trim();
    final password = _password.text;
    setState(() => _tooShort = passwordPolicyError(password) != null);
    if (email.isEmpty || _tooShort) return;
    ref
        .read(connectedAccountsNotifierProvider.notifier)
        .linkEmailPassword(
          email: email,
          password: password,
          locale: AppLocalizations.of(context).localeName,
        );
  }

  /// The code page is pushed over this one, which closes after it: whoever
  /// waits for this page reads the list once the code is confirmed.
  void _onDone(int? previous, int next) {
    final state = ref.read(connectedAccountsNotifierProvider);
    if (state.lastAction != ConnectedAccountsAction.setPassword) return;
    if (state.actionError case final error?) {
      showAppSnackBar(
        ScaffoldMessenger.of(context),
        linkErrorMessage(
          AppLocalizations.of(context),
          error,
          ConnectedAccountsAction.setPassword,
        ),
      );
      return;
    }
    final navigator = Navigator.of(context);
    navigator
        .push(
          MaterialPageRoute<void>(
            builder: (_) => OtpVerifyScreen(email: _email.text.trim()),
          ),
        )
        .then((_) {
          if (mounted) navigator.pop();
        });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final busy = ref.watch(
      connectedAccountsNotifierProvider.select((s) => s.busy),
    );
    ref.listen(
      connectedAccountsNotifierProvider.select((s) => s.actionSeq),
      _onDone,
    );
    final condition = l10n.passwordMinChars(kPasswordMinLength);
    final minHeight = context.metrics.compact ? 52.0 : null;
    return AuthFormPage(
      title: l10n.settingsAddPassword,
      fields: [
        LabelledField(
          fieldKey: const Key('set-password-email'),
          label: l10n.fieldEmail,
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          textInputAction: TextInputAction.next,
          minHeight: minHeight,
        ),
        LabelledField(
          fieldKey: const Key('set-password-password'),
          label: l10n.fieldPassword,
          controller: _password,
          hint: condition,
          error: _tooShort ? condition : null,
          obscure: true,
          autofillHints: const [AutofillHints.newPassword],
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => busy ? null : _submit(),
          minHeight: minHeight,
        ),
      ],
      submit: AuthSubmit(
        key: const Key('set-password-submit'),
        label: l10n.addPasswordSubmit,
        busy: busy,
        onPressed: _submit,
      ),
      secondary: const _Note(),
    );
  }
}

/// What the button does, in the theme of the page.
class _Note extends StatelessWidget {
  const _Note();

  @override
  Widget build(BuildContext context) => Text(
    AppLocalizations.of(context).addPasswordIntro,
    textAlign: TextAlign.center,
    style: context.type.muted(
      context.metrics.compact ? TextSize.s13 : TextSize.s14,
    ),
  );
}
