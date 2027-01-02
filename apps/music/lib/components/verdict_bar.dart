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

/// The notes of a run by verdict: one bar in four parts, then what each part
/// is, in two columns.
///
/// Drawings: `Refonte-bilan-*`, `Refonte-batterie-bilan-*`.
class VerdictBar extends StatelessWidget {
  const VerdictBar({
    super.key,
    required this.perfect,
    required this.good,
    required this.off,
    required this.missed,
  });

  /// How many, and the words that follow the number.
  final (int, String) perfect;
  final (int, String) good;
  final (int, String) off;
  final (int, String) missed;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final dark = tokens.brightness == Brightness.dark;
    final parts = [
      (perfect, tokens.success),
      (good, dark ? const Color(0xFF3E9A72) : const Color(0xFF5FAE8B)),
      (off, dark ? const Color(0xFFFFC2BC) : const Color(0xFFD9737A)),
      (missed, tokens.error),
    ];
    Widget legend(((int, String), Color) part) {
      final ((count, words), color) = part;
      return Expanded(
        child: Row(
          spacing: compact ? 6 : 10,
          children: [
            _part(color, 10, 10),
            Flexible(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '$count',
                      style: context.type.text(
                        compact ? TextSize.s13 : TextSize.s16,
                        weight: FontWeight.w700,
                      ),
                    ),
                    TextSpan(text: ' $words'),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.muted(
                  compact ? TextSize.s13 : TextSize.s16,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: compact ? 10 : 16,
          child: Row(
            spacing: 2,
            children: [
              for (final ((count, _), color) in parts)
                if (count > 0)
                  Expanded(
                    flex: count,
                    child: _part(color, null, double.infinity),
                  ),
            ],
          ),
        ),
        SizedBox(height: compact ? 7 : 15),
        Row(children: [legend(parts[0]), legend(parts[1])]),
        SizedBox(height: compact ? 2 : 7),
        Row(children: [legend(parts[2]), legend(parts[3])]),
      ],
    );
  }

  static Widget _part(Color color, double? width, double height) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(3),
    ),
  );
}
