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

/// Gives every button below it another of the drawn sizes.
///
/// The looks themselves are Flutter's buttons, styled by the theme (see
/// `withButtonSize`): filled, elevated, outlined and text.
///
/// Drawings: `Refonte-systeme`, `Refonte-supprimer-compte-*`.
class ButtonScale extends StatelessWidget {
  const ButtonScale({super.key, required this.size, required this.child});

  final ButtonSize size;
  final Widget child;

  @override
  Widget build(BuildContext context) => Theme(
    data: withButtonSize(
      Theme.of(context),
      context.tokens,
      context.metrics,
      size,
    ),
    child: child,
  );
}

/// The action that erases something for good, in a confirmation.
///
/// Drawings: `Refonte-supprimer-compte-*`, `Refonte-collection-supprimer-*`.
class DangerButton extends StatelessWidget {
  const DangerButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.size = ButtonSize.large,
  });

  final String label;
  final VoidCallback? onPressed;
  final ButtonSize size;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return FilledButton(
      onPressed: onPressed,
      style: cymbraButtonStyle(
        tokens,
        context.metrics,
        size: size,
        background: tokens.error,
        foreground: tokens.onError,
      ),
      child: Text(label),
    );
  }
}

/// A way out that stays in the background: words only, in the muted colour.
///
/// Drawings: `Refonte-premier-lancement-*`, `Refonte-premier-morceau-*`.
class QuietButton extends StatelessWidget {
  const QuietButton({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onPressed,
    style: cymbraButtonStyle(
      context.tokens,
      context.metrics,
      size: ButtonSize.medium,
      background: Colors.transparent,
      foreground: context.tokens.mutedText,
      weight: FontWeight.w600,
    ),
    child: Text(label),
  );
}
