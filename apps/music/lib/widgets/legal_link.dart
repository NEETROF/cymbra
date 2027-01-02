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

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/gen/app_localizations.dart';
import '../services/legal_links.dart';
import '../state/app_locale.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';

/// "By continuing, you accept the terms and the privacy policy", with both
/// references tappable.
///
/// Shown on every surface where a user signs in or creates an account (spec
/// `legal-links`, "Consent notice at account entry"), so an account is never
/// created without it, whichever way the user reached sign-in. Links go through
/// [legalLinkLauncherProvider], so a test asserts on the [Uri] instead of on a
/// browser, and follow the active locale.
class LegalConsent extends ConsumerStatefulWidget {
  const LegalConsent({super.key});

  @override
  ConsumerState<LegalConsent> createState() => _LegalConsentState();
}

class _LegalConsentState extends ConsumerState<LegalConsent> {
  late final _terms = TapGestureRecognizer()
    ..onTap = () => _open((l) => l.terms);
  late final _privacy = TapGestureRecognizer()
    ..onTap = () => _open((l) => l.privacy);

  void _open(Uri Function(LegalLinks links) pick) {
    final links = legalLinksFor(ref.read(appLocaleProvider).languageCode);
    ref.read(legalLinkLauncherProvider).open(pick(links));
  }

  @override
  void dispose() {
    _terms.dispose();
    _privacy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final link = emphasis(color: context.tokens.text);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: l10n.entryLegalPrefix),
          TextSpan(
            text: l10n.legalTermsInline,
            style: link,
            recognizer: _terms,
          ),
          TextSpan(text: l10n.entryLegalSeparator),
          TextSpan(
            text: l10n.legalPrivacyInline,
            style: link,
            recognizer: _privacy,
          ),
          TextSpan(text: l10n.entryLegalSuffix),
        ],
      ),
      textAlign: TextAlign.center,
      style: context.type.muted(
        compact ? TextSize.s12 : TextSize.s14,
        height: compact ? 17 / 12 : 20 / 14,
      ),
    );
  }
}
