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
import '../../l10n/gen/app_localizations.dart';
import '../../services/auth_service.dart';
import '../../state/auth_flow.dart';
import '../../theme/cymbra_metrics.dart';
import '../../widgets/app_snackbar.dart';
import 'auth_messages.dart';
import 'auth_scaffold.dart';

/// Email-verification step (spec: "Email verification by code"). The user pastes
/// the emailed code; on success — when the password is known (came from sign-up or
/// a sign-in that hit `FAILED_PRECONDITION`) — the app signs in directly,
/// otherwise it returns to sign-in. Offers a resend wired to `ResendVerification`.
///
/// Drawings: `Refonte-connexion-code-*`.
class OtpVerifyScreen extends ConsumerStatefulWidget {
  const OtpVerifyScreen({super.key, required this.email, this.password});

  final String email;

  /// When present, sign in automatically after a successful verification.
  final String? password;

  @override
  ConsumerState<OtpVerifyScreen> createState() => _OtpVerifyScreenState();
}

class _OtpVerifyScreenState extends ConsumerState<OtpVerifyScreen> {
  final _code = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final code = _code.text.trim();
    if (code.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(authFlowProvider).verifyEmail(code);
      if (widget.password != null) {
        await ref
            .read(authFlowProvider)
            .signInEmail(email: widget.email, password: widget.password!);
        if (mounted) leaveAuthPages(context);
      } else {
        if (mounted) {
          showAppSnackBar(ScaffoldMessenger.of(context), l10n.otpVerifiedSnack);
          Navigator.of(context).pop();
        }
      }
    } on AuthException catch (e) {
      if (mounted) {
        showAuthError(context, e, fallback: l10n.otpInvalidFallback);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref
          .read(authFlowProvider)
          .resendVerification(widget.email, locale: l10n.localeName);
      if (mounted) {
        showAppSnackBar(ScaffoldMessenger.of(context), l10n.otpResentSnack);
      }
    } on AuthException catch (e) {
      if (mounted) showAuthError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sent = l10n.otpIntro(widget.email);
    return AuthFormPage(
      title: l10n.otpTitle,
      intro: EmphasisText(
        context.metrics.compact ? sent : '$sent ${l10n.codeCopyHint}',
        strong: widget.email,
      ),
      fields: [
        CodeField(
          fieldKey: const Key('otp-code'),
          controller: _code,
          onSubmitted: (_) => _busy ? null : _verify(),
          alone: true,
        ),
      ],
      submit: AuthSubmit(
        key: const Key('otp-verify'),
        label: l10n.otpVerify,
        icon: Icons.check,
        busy: _busy,
        onPressed: _verify,
      ),
      secondary: ResendButton(
        key: const Key('otp-resend'),
        onPressed: _busy ? null : _resend,
      ),
    );
  }
}
