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

/// A text button that ends with an icon, for what opens elsewhere.
///
/// Drawings: `Refonte-accueil-provisoire-*`.
class TrailingIconButton extends StatelessWidget {
  const TrailingIconButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.iconSize = 20,
    this.padding = 6,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final double iconSize;
  final double padding;

  @override
  Widget build(BuildContext context) => ButtonScale(
    size: ButtonSize.small,
    child: TextButton.icon(
      onPressed: onPressed,
      iconAlignment: IconAlignment.end,
      icon: Icon(icon, size: iconSize),
      style: ButtonStyle(
        padding: WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: padding),
        ),
      ),
      label: Text(label),
    ),
  );
}
