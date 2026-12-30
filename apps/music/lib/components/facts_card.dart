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

/// A few facts to read under one title, each with its value: nothing to touch.
///
/// Drawings: `Refonte-lecon-morceau-reglages-*`.
class FactsCard extends StatelessWidget {
  const FactsCard({super.key, required this.title, required this.facts});

  final String title;
  final List<(String, String)> facts;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final size = compact ? TextSize.s13 : TextSize.s16;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tokens.raised,
        borderRadius: BorderRadius.circular(compact ? 12 : 18),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          compact ? 14 : 20,
          compact ? 12 : 20,
          compact ? 14 : 20,
          compact ? 6 : 12,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                title,
                style: context.type.text(
                  compact ? TextSize.s14 : TextSize.s18,
                  weight: FontWeight.w700,
                ),
              ),
            ),
            SizedBox(height: compact ? 6 : 14),
            for (final (label, value) in facts) ...[
              const Divider(height: 1),
              MergeSemantics(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: compact ? 33 : 51),
                  child: Row(
                    spacing: Gaps.md,
                    children: [
                      Expanded(
                        child: Text(
                          label,
                          style: context.type.muted(
                            size,
                            weight: FontWeight.w500,
                          ),
                        ),
                      ),
                      Text(
                        value,
                        style: context.type.text(size, weight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
