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
import '../../services/auth_service.dart';
import '../../state/auth_flow.dart';
import '../../theme/cymbra_metrics.dart';
import '../../widgets/legal_link.dart';
import 'auth_messages.dart';
import 'auth_scaffold.dart';
import 'otp_verify_screen.dart';

/// Email sign-up (spec: "Email sign-up"). Validates the password against the
/// backend policy before submitting, calls `SignUpLocal`, and advances to OTP
/// verification. `ALREADY_EXISTS` becomes an "email already in use" message.
///
/// Drawings: `Refonte-connexion-compte-*`.
class EmailSignUpScreen extends ConsumerStatefulWidget {
  const EmailSignUpScreen({super.key});

  @override
  ConsumerState<EmailSignUpScreen> createState() => _EmailSignUpScreenState();
}

class _EmailSignUpScreenState extends ConsumerState<EmailSignUpScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _passwordTooShort = false;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    final password = _password.text;
    final tooShort = passwordPolicyError(password) != null;
    setState(() => _passwordTooShort = tooShort);
    if (email.isEmpty || tooShort) return;

    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      await ref
          .read(authFlowProvider)
          .signUp(email: email, password: password, locale: l10n.localeName);
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => OtpVerifyScreen(email: email, password: password),
          ),
        );
      }
    } on AuthException catch (e) {
      if (mounted) {
        showAuthError(context, e, fallback: l10n.signUpFallback);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final condition = l10n.passwordMinChars(kPasswordMinLength);
    return AuthFormPage(
      title: l10n.signUpTitle,
      fields: [
        LabelledField(
          fieldKey: const Key('signup-email'),
          label: l10n.fieldEmail,
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          textInputAction: TextInputAction.next,
          minHeight: compact ? 52 : null,
        ),
        LabelledField(
          fieldKey: const Key('signup-password'),
          label: l10n.fieldPassword,
          hint: condition,
          error: _passwordTooShort ? condition : null,
          controller: _password,
          obscure: true,
          autofillHints: const [AutofillHints.newPassword],
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _busy ? null : _submit(),
          minHeight: compact ? 52 : null,
        ),
      ],
      submit: AuthSubmit(
        key: const Key('signup-submit'),
        label: l10n.signUpButton,
        busy: _busy,
        onPressed: _submit,
      ),
      secondary: const LegalConsent(),
    );
  }
}
