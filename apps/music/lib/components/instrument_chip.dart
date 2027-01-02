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
import 'chips.dart';

/// Whether an instrument is plugged in, at the top of a play surface.
///
/// Drawings: `Refonte-lecon-*` ("Piano connecté").
class InstrumentChip extends StatelessWidget {
  const InstrumentChip({
    super.key,
    required this.label,
    required this.icon,
    this.tone,
  });

  final String label;
  final IconData icon;

  /// Null while nothing is plugged in: the icon stays quiet.
  final StatusTone? tone;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    return Material(
      color: tokens.surface,
      shape: const StadiumBorder(),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: compact ? 32 : 40),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: Gaps.sm,
            children: [
              Icon(
                icon,
                size: compact ? 18 : 20,
                color: tone?.colorIn(tokens) ?? tokens.mutedText,
              ),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.text(
                    compact ? TextSize.s13 : TextSize.s15,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
