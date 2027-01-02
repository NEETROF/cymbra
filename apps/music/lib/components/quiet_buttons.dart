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

/// A second action beside a full button: words, after an icon or not, in the
/// colour of the text.
///
/// Drawings: `Refonte-echange-*` ("Garder mes trois"), `Refonte-bilan-*`.
class PlainButton extends StatelessWidget {
  const PlainButton({
    super.key,
    required this.label,
    this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      foregroundColor: context.tokens.text,
      iconColor: context.tokens.text,
    ),
    icon: switch (icon) {
      final icon? => Icon(icon),
      null => null,
    },
    label: Text(label),
  );
}

/// Opens the confirmation of an action that erases something for good. The
/// action itself is a `DangerButton`, in that confirmation.
///
/// Drawings: `Refonte-reglages-app-*` ("Supprimer mon compte").
class QuietDangerButton extends StatelessWidget {
  const QuietDangerButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final metrics = context.metrics;
    return TextButton.icon(
      onPressed: onPressed,
      icon: Icon(icon),
      label: Text(label),
      style:
          cymbraButtonStyle(
            context.tokens,
            metrics,
            size: ButtonSize.medium,
            background: Colors.transparent,
            foreground: context.tokens.error,
          ).copyWith(
            // Aligned with the rows of the cards on a large screen.
            alignment: metrics.compact
                ? Alignment.center
                : Alignment.centerLeft,
            padding: metrics.compact
                ? null
                : const WidgetStatePropertyAll(
                    EdgeInsets.symmetric(horizontal: Gaps.xxl),
                  ),
          ),
    );
  }
}

/// The action at the end of a row, in a column of equal buttons.
///
/// Drawings: `Refonte-connexions-*` ("Relier"), `Refonte-connexions-retirer-*`
/// ("Retirer", with an outline).
class RowButton extends StatelessWidget {
  const RowButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.semanticLabel,
    this.outlined = false,
  });

  final String label;

  /// Names the row too, for a screen reader.
  final String? semanticLabel;
  final VoidCallback? onPressed;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final metrics = context.metrics;
    final style = cymbraButtonStyle(
      tokens,
      metrics,
      size: ButtonSize.small,
      background: outlined ? Colors.transparent : tokens.raised,
      foreground: outlined ? tokens.text : tokens.accent,
      weight: outlined ? FontWeight.w600 : FontWeight.w700,
    );
    return ConstrainedBox(
      constraints: BoxConstraints(minWidth: metrics.compact ? 100 : 120),
      child: OutlinedButton(
        onPressed: onPressed,
        style: outlined
            ? style.copyWith(
                side: WidgetStatePropertyAll(
                  BorderSide(color: tokens.mutedText),
                ),
              )
            : style,
        child: Text(label, semanticsLabel: semanticLabel),
      ),
    );
  }
}
