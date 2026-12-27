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

/// Where a delay falls: up to [limitMs] everything works, beyond it only a part.
///
/// Drawings: `Refonte-micro-regle-*`, `Refonte-micro-lent-*`.
class DelayGauge extends StatelessWidget {
  const DelayGauge({
    super.key,
    required this.ms,
    required this.limitMs,
    required this.withinLabel,
    required this.beyondLabel,
    required this.semanticLabel,
  });

  final double ms;
  final double limitMs;
  final String withinLabel;
  final String beyondLabel;
  final String semanticLabel;

  /// The delay at the right end. A longer one stays at the end.
  static const double _full = 200;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final within = ms <= limitMs;
    final height = compact ? 30.0 : 52.0;
    final marker = compact ? 5.0 : 7.0;
    final radius = BorderRadius.circular(height / 4);
    Text label(String text, Color color) => Text(
      text,
      style: context.type.text(
        compact ? TextSize.s13 : TextSize.s17,
        weight: FontWeight.w600,
        color: color,
      ),
    );
    return Semantics(
      label: semanticLabel,
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, box) {
          final split = box.maxWidth * limitMs / _full;
          final at = box.maxWidth * (ms / _full).clamp(0, 1);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: height + 16,
                child: Stack(
                  children: [
                    Positioned(
                      left: 0,
                      top: 8,
                      width: split,
                      height: height,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: tokens.success.withValues(alpha: .3),
                          borderRadius: radius,
                        ),
                      ),
                    ),
                    Positioned(
                      left: split + 4,
                      right: 0,
                      top: 8,
                      height: height,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: tokens.raised,
                          borderRadius: radius,
                        ),
                      ),
                    ),
                    Positioned(
                      left: (at - marker / 2).clamp(0, box.maxWidth - marker),
                      top: 1,
                      bottom: 1,
                      width: marker,
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          shape: const StadiumBorder(),
                          color: within ? tokens.success : tokens.leftHand,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: compact ? 2 : 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: split,
                    child: label(withinLabel, tokens.success),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: label(
                      beyondLabel,
                      within ? tokens.mutedText : tokens.leftHand,
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
