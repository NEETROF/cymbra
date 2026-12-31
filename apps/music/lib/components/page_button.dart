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

/// A neutral action set directly on the page, in the colour of the cards.
///
/// On a card or a dialog, the neutral action is Flutter's [OutlinedButton].
///
/// Drawings: `Refonte-batterie-regler-*`, `Refonte-micro-*`, `Refonte-direct-*`,
/// `Refonte-parcours-acquis-*`.
class PageButton extends StatelessWidget {
  const PageButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.size = ButtonSize.large,
    this.quietIcon = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final ButtonSize size;

  /// Whether the icon stays behind the words.
  final bool quietIcon;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final icon = this.icon;
    return FilledButton.icon(
      onPressed: onPressed,
      style: cymbraButtonStyle(
        tokens,
        context.metrics,
        size: size,
        background: tokens.surface,
        foreground: tokens.text,
        weight: FontWeight.w600,
      ),
      icon: icon == null
          ? null
          : quietIcon
          ? Icon(
              icon,
              size: context.metrics.compact ? 18 : 20,
              color: tokens.mutedText,
            )
          : Icon(icon),
      label: Text(label, textAlign: TextAlign.center),
    );
  }
}
