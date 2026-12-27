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

import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';

/// A plain card of the theme.
///
/// Drawings: `Refonte-revoir-*`.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.tokens.surface,
      borderRadius: BorderRadius.circular(context.metrics.compact ? 16 : 24),
    ),
    child: Padding(padding: padding ?? EdgeInsets.zero, child: child),
  );
}

/// The neutral buttons placed straight on the page: on a panel they are a step
/// lighter, on the page they have the ground of the panels.
class PageButtons extends StatelessWidget {
  const PageButtons({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => OutlinedButtonTheme(
    data: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: context.tokens.surface,
      ).merge(OutlinedButtonTheme.of(context).style),
    ),
    child: child,
  );
}

/// A button at least as wide as in the drawing, whatever its word.
class WideButton extends StatelessWidget {
  const WideButton({super.key, required this.width, required this.child});

  final double width;
  final Widget child;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(minWidth: width),
    child: child,
  );
}

/// A round button: the main action when [filled], a neutral one otherwise.
class RoundButton extends StatelessWidget {
  const RoundButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.filled = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      iconSize: filled ? (compact ? 26 : 32) : (compact ? 22 : 26),
      style: IconButton.styleFrom(
        fixedSize: Size.square(compact ? CymbraMetrics.touch : 56),
        backgroundColor: filled ? tokens.accent : tokens.raised,
        foregroundColor: filled ? tokens.onAccent : tokens.text,
        disabledBackgroundColor: tokens.raised.withValues(alpha: .4),
        disabledForegroundColor: tokens.mutedText.withValues(alpha: .6),
      ),
      icon: Icon(icon),
    );
  }
}
