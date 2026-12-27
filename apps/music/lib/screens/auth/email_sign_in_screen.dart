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
import '../../components/labelled_field.dart';
import '../../components/success_notice.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../services/auth_service.dart';
import '../../state/auth_flow.dart';
import '../../theme/app_theme.dart';
import '../../theme/cymbra_metrics.dart';
import '../../theme/cymbra_type.dart';
import 'auth_messages.dart';
import 'auth_scaffold.dart';
import 'email_sign_up_screen.dart';
import 'forgot_password_screen.dart';
import 'otp_verify_screen.dart';

/// Email sign-in (spec: "Email sign-in"). Distinguishes wrong-credential,
/// lockout, and unverified — the latter routes to the verification step rather
/// than failing. On success the [SessionNotifier] takes over (handle onboarding
/// if needed) and we leave the pages of the sign-in.
///
/// Drawings: `Refonte-connexion-email-*`, `Refonte-connexion-oubli-fait-*`.
class EmailSignInScreen extends ConsumerStatefulWidget {
  const EmailSignInScreen({super.key});

  @override
  ConsumerState<EmailSignInScreen> createState() => _EmailSignInScreenState();
}

class _EmailSignInScreenState extends ConsumerState<EmailSignInScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _passwordChanged = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    final password = _password.text;
    if (email.isEmpty || password.isEmpty) return;

    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      await ref
          .read(authFlowProvider)
          .signInEmail(email: email, password: password);
      if (mounted) leaveAuthPages(context);
    } on AuthException catch (e) {
      if (!mounted) return;
      if (e.error == AuthError.failedPrecondition) {
        // Email not verified yet — route to verification, carrying the password
        // so a successful verify signs the user straight in.
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => OtpVerifyScreen(email: email, password: password),
          ),
        );
        return;
      }
      showAuthError(
        context,
        e,
        fallback: e.error == AuthError.rateLimited
            ? l10n.signInRateLimitedFallback
            : l10n.authErrUnauthenticated,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _create() => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => const EmailSignUpScreen()));

  Future<void> _forgot() async {
    final email = await Navigator.of(context).push(
      MaterialPageRoute<String>(builder: (_) => const ForgotPasswordScreen()),
    );
    if (email == null || !mounted) return;
    _email.text = email;
    _password.clear();
    setState(() => _passwordChanged = true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    return AuthFormPage(
      title: l10n.signIn,
      notice: _passwordChanged ? const _PasswordChanged() : null,
      fields: [
        LabelledField(
          fieldKey: const Key('signin-email'),
          label: l10n.fieldEmail,
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          textInputAction: TextInputAction.next,
          minHeight: compact ? 52 : null,
        ),
        LabelledField(
          fieldKey: const Key('signin-password'),
          label: l10n.fieldPassword,
          controller: _password,
          obscure: true,
          autofillHints: const [AutofillHints.password],
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _busy ? null : _submit(),
          minHeight: compact ? 52 : null,
        ),
      ],
      underFields: _QuietAction(
        key: const Key('signin-forgot'),
        label: l10n.signInForgotPassword,
        onPressed: _busy ? null : _forgot,
      ),
      submit: AuthSubmit(
        key: const Key('signin-submit'),
        label: l10n.signIn,
        busy: _busy,
        onPressed: _submit,
      ),
      secondary: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (!compact) _FirstTime(l10n.signInFirstTime),
          _QuietAction(
            key: const Key('signin-create'),
            label: l10n.signInCreateAccount,
            onPressed: _busy ? null : _create,
          ),
        ],
      ),
    );
  }
}

class _FirstTime extends StatelessWidget {
  const _FirstTime(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: context.type.muted(TextSize.s16));
}

class _QuietAction extends StatelessWidget {
  const _QuietAction({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => ButtonScale(
    size: context.metrics.compact ? ButtonSize.medium : ButtonSize.small,
    child: TextButton(onPressed: onPressed, child: Text(label)),
  );
}

/// Said once, on the way back from choosing a new password.
///
/// Drawings: `Refonte-connexion-oubli-fait-*`.
class _PasswordChanged extends StatelessWidget {
  const _PasswordChanged();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    return SuccessNotice(
      title: l10n.resetDoneTitle,
      text: compact ? l10n.resetDoneTextShort : l10n.resetDoneText,
    );
  }
}
