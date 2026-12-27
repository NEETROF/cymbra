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

import '../../components/code_field.dart';
import '../../components/labelled_field.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../services/auth_policy.dart';
import '../../services/auth_service.dart';
import '../../state/auth_flow.dart';
import '../../theme/cymbra_metrics.dart';
import '../../widgets/app_snackbar.dart';
import 'auth_messages.dart';
import 'auth_scaffold.dart';

/// Forgot-password flow (spec: "Forgot password reset by code"). Step 1 requests
/// a reset for an email with identical UX whether or not the account exists (no
/// enumeration). Step 2 takes the emailed code + a new password and calls
/// `ResetPassword`; the sign-in page then says that all sessions were signed out.
///
/// Drawings: `Refonte-connexion-oubli-*`, `Refonte-connexion-oubli-code-*`.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key, this.initialEmail});

  /// The address of the account, when the player is signed in and changes the
  /// password from the settings.
  final String? initialEmail;

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  late final _email = TextEditingController(text: widget.initialEmail);
  final _code = TextEditingController();
  final _newPassword = TextEditingController();
  bool _passwordTooShort = false;
  bool _requested = false;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _newPassword.dispose();
    super.dispose();
  }

  Future<void> _request() async {
    final email = _email.text.trim();
    if (email.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final again = _requested;
    setState(() => _busy = true);
    try {
      await ref
          .read(authFlowProvider)
          .requestPasswordReset(email, locale: l10n.localeName);
      // No-enumeration: the same confirmation regardless of whether it exists.
      if (mounted) {
        setState(() => _requested = true);
        if (again) {
          showAppSnackBar(ScaffoldMessenger.of(context), l10n.resetSentSnack);
        }
      }
    } on AuthException catch (e) {
      if (mounted) showAuthError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// On success, goes back to the sign-in page with the e-mail: that page says
  /// that the password changed and waits for the new one.
  Future<void> _reset() async {
    final code = _code.text.trim();
    final newPassword = _newPassword.text;
    final tooShort = passwordPolicyError(newPassword) != null;
    setState(() => _passwordTooShort = tooShort);
    if (code.isEmpty || tooShort) return;

    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      await ref
          .read(authFlowProvider)
          .resetPassword(code: code, newPassword: newPassword);
      if (mounted) Navigator.of(context).pop(_email.text.trim());
    } on AuthException catch (e) {
      if (mounted) {
        showAuthError(context, e, fallback: l10n.resetInvalidCodeFallback);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) =>
      _requested ? _choosePassword(context) : _askEmail(context);

  Widget _askEmail(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    return AuthFormPage(
      key: const ValueKey('forgot-ask'),
      title: l10n.resetTitle,
      intro: Text(compact ? l10n.resetIntroShort : l10n.resetIntro),
      fields: [
        LabelledField(
          fieldKey: const Key('forgot-email'),
          label: l10n.fieldEmail,
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _busy ? null : _request(),
          minHeight: compact ? 52 : null,
        ),
      ],
      submit: AuthSubmit(
        key: const Key('forgot-request'),
        label: l10n.resetSendCode,
        busy: _busy,
        onPressed: _request,
      ),
    );
  }

  Widget _choosePassword(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final email = _email.text.trim();
    final sent = l10n.resetSentTo(email);
    final condition = l10n.passwordMinChars(kPasswordMinLength);
    return AuthFormPage(
      key: const ValueKey('forgot-choose'),
      title: l10n.fieldNewPassword,
      intro: EmphasisText(
        compact ? sent : '$sent ${l10n.codeCopyHint}',
        strong: email,
      ),
      fields: [
        CodeField(fieldKey: const Key('forgot-code'), controller: _code),
        LabelledField(
          fieldKey: const Key('forgot-new-password'),
          label: l10n.fieldNewPassword,
          hint: condition,
          error: _passwordTooShort ? condition : null,
          controller: _newPassword,
          obscure: true,
          autofillHints: const [AutofillHints.newPassword],
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _busy ? null : _reset(),
          minHeight: compact ? 52 : null,
        ),
      ],
      submit: AuthSubmit(
        key: const Key('forgot-reset'),
        label: l10n.resetSetNewPassword,
        busy: _busy,
        onPressed: _reset,
      ),
      secondary: ResendButton(
        key: const Key('forgot-resend'),
        onPressed: _busy ? null : _request,
      ),
    );
  }
}
