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

import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';

/// A small round mark: a state, or a step.
///
/// Drawings: `Refonte-accueil-provisoire-*`.
class StatusDot extends StatelessWidget {
  const StatusDot({super.key, required this.color, this.size = 9});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

/// Steps done, out of all of them.
///
/// Drawings: `Refonte-accueil-provisoire-*`.
class StepDots extends StatelessWidget {
  const StepDots({super.key, required this.done, required this.total});

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$done / $total',
    child: Wrap(
      alignment: WrapAlignment.end,
      spacing: 5,
      runSpacing: 5,
      children: [
        for (var i = 0; i < total; i++)
          StatusDot(
            color: i < done ? context.tokens.success : context.tokens.line,
          ),
      ],
    ),
  );
}

/// A day of the week, filled when it was played.
///
/// Drawings: `Refonte-accueil-provisoire-*`.
class DayCell extends StatelessWidget {
  const DayCell({super.key, required this.label, required this.played});

  final String label;
  final bool played;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: played ? tokens.accent : tokens.raised,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Center(
        child: Text(
          label,
          style: context.type.text(
            TextSize.s14,
            weight: FontWeight.w700,
            color: played ? tokens.onAccent : tokens.mutedText,
          ),
        ),
      ),
    );
  }
}
