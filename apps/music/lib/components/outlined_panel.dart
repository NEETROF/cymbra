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

/// The outline of a card whose content has not come yet, with what to do about
/// it inside.
///
/// Drawings: `Refonte-direct-attente-*`.
class OutlinedPanel extends StatelessWidget {
  const OutlinedPanel({super.key, required this.child, this.side});

  final Widget child;

  /// The room on both sides, where it is not the usual one.
  final double? side;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border.all(color: context.tokens.line, width: 2),
      borderRadius: BorderRadius.circular(context.metrics.card),
    ),
    child: Center(
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: side ?? (context.metrics.compact ? 20 : 44),
        ),
        child: child,
      ),
    ),
  );
}
