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
import '../theme/cymbra_type.dart';

/// The flame with the number of days in a row; at zero it stays, muted, and so
/// it does alone while the number is not known.
///
/// Drawings: `Refonte-places-mobile`, `Refonte-serie-*-mobile`,
/// `Refonte-accueil-provisoire-attente-mobile`.
class StreakFlame extends StatelessWidget {
  const StreakFlame({
    super.key,
    required this.days,
    required this.semanticLabel,
    required this.onPressed,
  });

  final int? days;
  final String semanticLabel;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final lit = (days ?? 0) > 0;
    final colour = lit ? tokens.accent : tokens.mutedText;
    return Semantics(
      button: true,
      label: semanticLabel,
      onTap: onPressed,
      excludeSemantics: true,
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onPressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: CymbraMetrics.touch,
            minHeight: CymbraMetrics.touch,
          ),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: lit ? tokens.accentSoft : tokens.raised,
                shape: const StadiumBorder(),
              ),
              child: SizedBox(
                height: 32,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Gaps.md),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: Gaps.xs,
                    children: [
                      Icon(
                        Icons.local_fire_department,
                        size: 19,
                        color: colour,
                      ),
                      if (days case final days?)
                        Text(
                          '$days',
                          style: context.type.text(
                            TextSize.s15,
                            weight: FontWeight.w700,
                            color: colour,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
