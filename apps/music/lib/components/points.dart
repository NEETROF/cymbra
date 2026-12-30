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
import 'buttons.dart';

/// The points the player can spend, or those a run just [won].
///
/// Drawings: `Refonte-sons-*`, top right, and `Refonte-bilan-*`.
class PointsPill extends StatelessWidget {
  const PointsPill({super.key, required this.label, this.won = false});

  final String label;

  /// Drawn a little lower on a phone.
  final bool won;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    // ignore: repeated_structure, the other wears the colours of Discord
    return Container(
      constraints: BoxConstraints(minHeight: compact ? (won ? 32 : 36) : 40),
      padding: EdgeInsets.only(
        left: compact ? 16 : (won ? 20 : 18),
        right: compact ? (won ? 16 : 14) : (won ? 20 : 17),
      ),
      decoration: ShapeDecoration(
        shape: const StadiumBorder(),
        color: tokens.accentSoft,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          Icon(
            Icons.stars_rounded,
            size: compact ? 18 : 21,
            color: tokens.accent,
          ),
          Text(
            label,
            style: context.type.text(
              compact ? TextSize.s14 : TextSize.s16,
              weight: FontWeight.w700,
              color: tokens.accent,
            ),
          ),
        ],
      ),
    );
  }
}

/// A price in points the player does not have to pay, crossed out on a picture.
///
/// Drawings: `Refonte-sons-offerts-*`, `Refonte-batterie-sons-offerts-*`.
class WaivedPrice extends StatelessWidget {
  const WaivedPrice({
    super.key,
    required this.label,
    required this.semanticLabel,
  });

  final String label;

  /// Says that it is not to be paid: the line through it cannot be heard.
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    return Semantics(
      label: semanticLabel,
      excludeSemantics: true,
      // ignore: repeated_structure, a crossed-out price on a picture, not a state
      child: Container(
        constraints: BoxConstraints(minHeight: compact ? 24 : 28),
        padding: EdgeInsets.only(
          left: compact ? 6 : 8,
          right: compact ? 8 : 10,
        ),
        decoration: ShapeDecoration(
          shape: const StadiumBorder(),
          color: tokens.surface,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            Icon(
              Icons.stars_rounded,
              size: compact ? 14 : 17,
              color: tokens.accent,
            ),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type
                    .text(
                      compact ? TextSize.s12 : TextSize.s14,
                      weight: FontWeight.w700,
                      // Whole pixels above and below, or the line moves.
                      height: compact ? 16 / 12 : 20 / 14,
                    )
                    .copyWith(
                      decoration: TextDecoration.lineThrough,
                      decorationThickness: 2.4,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A quiet action beside a title, with a sign on one side.
///
/// Drawings: `Refonte-sons-*` ("Ajouter un son", "Comment gagner des points").
class TitleAction extends StatelessWidget {
  const TitleAction({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.iconAfter = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final bool iconAfter;

  @override
  Widget build(BuildContext context) => ButtonScale(
    size: ButtonSize.small,
    child: TextButton.icon(
      onPressed: onPressed,
      iconAlignment: iconAfter ? IconAlignment.end : IconAlignment.start,
      style: ButtonStyle(
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: Gaps.sm),
        ),
        iconSize: WidgetStatePropertyAll(iconAfter ? 22 : 20),
        textStyle: WidgetStatePropertyAll(
          context.type.text(
            context.metrics.compact ? TextSize.s14 : TextSize.s15,
            weight: FontWeight.w600,
          ),
        ),
      ),
      icon: Icon(icon),
      label: Text(label),
    ),
  );
}

/// What unlocking costs, beside what the player has.
///
/// Drawings: `Refonte-sons-debloquer-*`.
class PriceBox extends StatelessWidget {
  const PriceBox({super.key, required this.price, this.balance, this.left});

  final String price;

  /// Null when the points of the player are not known.
  final String? balance;
  final String? left;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    return Container(
      constraints: BoxConstraints(minHeight: compact ? 64 : 76),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 14 : 20,
        vertical: Gaps.sm,
      ),
      decoration: BoxDecoration(
        color: tokens.raised,
        borderRadius: BorderRadius.circular(16),
      ),
      // ignore: repeated_structure, the others are screens not redesigned yet
      child: Row(
        spacing: Gaps.md,
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                if (balance case final balance?)
                  Text(
                    balance,
                    style: context.type.text(
                      compact ? TextSize.s14 : TextSize.s17,
                      weight: FontWeight.w600,
                    ),
                  ),
                if (left case final left?)
                  Text(
                    left,
                    style: context.type.muted(
                      compact ? TextSize.s14 : TextSize.s15,
                      weight: FontWeight.w500,
                    ),
                  ),
              ],
            ),
          ),
          Text(
            price,
            style: context.type.title(
              compact ? TitleSize.s20 : TitleSize.s26,
              color: tokens.accent,
            ),
          ),
        ],
      ),
    );
  }
}
