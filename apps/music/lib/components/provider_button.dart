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

import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'provider_mark.dart';

/// Whose account opens Cymbra.
enum SignInProvider { google, apple, email }

/// "Continue with …", in the colours the provider asks for.
///
/// Drawings: `Refonte-connexion-texte-*`, `Refonte-invitation-*`.
class ProviderButton extends StatelessWidget {
  const ProviderButton({
    super.key,
    required this.provider,
    required this.label,
    required this.onPressed,
  });

  final SignInProvider provider;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final dark = tokens.brightness == Brightness.dark;
    const white = Color(0xFFFFFFFF);
    const black = Color(0xFF000000);
    // Google and Apple set these colours for their own buttons.
    final (background, foreground, Color? outline) = switch (provider) {
      SignInProvider.google => (
        white,
        const Color(0xFF1F1F1F),
        dark ? null : const Color(0xFF747775),
      ),
      SignInProvider.apple => (
        dark ? white : black,
        dark ? black : white,
        null,
      ),
      SignInProvider.email => (tokens.surface, tokens.text, tokens.mutedText),
    };
    return FilledButton.icon(
      onPressed: onPressed,
      style:
          cymbraButtonStyle(
            tokens,
            context.metrics,
            size: ButtonSize.form,
            background: background,
            foreground: foreground,
          ).copyWith(
            minimumSize: WidgetStatePropertyAll(Size(0, compact ? 46 : 58)),
            textStyle: WidgetStatePropertyAll(
              context.type.text(
                compact ? TextSize.s16 : TextSize.s18,
                weight: FontWeight.w700,
              ),
            ),
            side: outline == null
                ? null
                : WidgetStatePropertyAll(BorderSide(color: outline)),
          ),
      icon: switch (provider) {
        SignInProvider.google => ProviderMark.google(size: compact ? 20 : 24),
        SignInProvider.apple => ProviderMark.icon(
          Icons.apple,
          size: compact ? 22 : 26,
        ),
        SignInProvider.email => ProviderMark.icon(
          Icons.mail_outline,
          size: compact ? 20 : 24,
        ),
      },
      label: Text(label, textAlign: TextAlign.center),
    );
  }
}
