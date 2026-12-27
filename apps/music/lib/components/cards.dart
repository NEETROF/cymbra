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

/// A sheet of ivory paper. Everything on it takes the ink colours: buttons,
/// texts and bars need no special case.
///
/// A plain card is Flutter's [Card], styled by the theme.
///
/// Drawings: `Refonte-places-*`, `Refonte-etat-*`.
class PaperSurface extends StatelessWidget {
  const PaperSurface({
    super.key,
    required this.child,
    this.padding,
    this.radius,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;

  /// Corners of a sheet as high as the page; the usual ones when left out.
  final double? radius;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens.onPaper;
    final metrics = context.metrics;
    return Theme(
      data: buildAppTheme(tokens, metrics),
      child: Material(
        color: tokens.paper,
        borderRadius: BorderRadius.circular(radius ?? metrics.paper),
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: padding ?? EdgeInsets.zero, child: child),
      ),
    );
  }
}

/// The outline of something not there yet, such as a free place.
///
/// Drawings: `Refonte-etat-accueil-vide-*`.
class EmptySlot extends StatelessWidget {
  const EmptySlot({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final metrics = context.metrics;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: tokens.line, width: 2),
        borderRadius: BorderRadius.circular(metrics.card),
      ),
      child: Center(
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: context.type.title(
            metrics.compact ? TitleSize.s16 : TitleSize.s20,
            weight: FontWeight.w700,
            color: tokens.mutedText,
          ),
        ),
      ),
    );
  }
}
