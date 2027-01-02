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

/// A figure of the countdown, over a halo that hides the notes behind it.
///
/// Drawings: `Refonte-compte-a-rebours-*`.
class CountdownFigure extends StatelessWidget {
  const CountdownFigure({super.key, required this.label, this.behind});

  final String label;

  /// What the notes fall on; the page of the app when not given.
  final Color? behind;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final background = behind ?? context.tokens.background;
    return SizedBox.square(
      dimension: compact ? 240 : 480,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            colors: [
              background.withValues(alpha: .95),
              background.withValues(alpha: 0),
            ],
            stops: const [.35, 1],
          ),
        ),
        child: Center(
          child: Text(
            label,
            textScaler: TextScaler.noScaling,
            style: context.type.title(
              compact ? TitleSize.s120 : TitleSize.s240,
              color: context.tokens.accent,
            ),
          ),
        ),
      ),
    );
  }
}
