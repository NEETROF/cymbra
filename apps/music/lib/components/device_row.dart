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

/// A device in a short list where one is chosen, and where another may not be
/// possible: its [note] says why.
///
/// Drawings: `Refonte-micro-entree-*`, `Refonte-micro-sans-fil-*`.
class DeviceRow extends StatelessWidget {
  const DeviceRow({
    super.key,
    required this.icon,
    required this.name,
    required this.note,
    this.selected = false,
    this.onTap,
  });

  final IconData icon;
  final String name;
  final String note;

  /// The one in use.
  final bool selected;

  /// Chooses it. Null when there is nothing to choose, or for one out of reach.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final reachable = selected || onTap != null;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      enabled: reachable,
      child: Material(
        color: selected ? tokens.accentSoft : tokens.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(compact ? 16 : 24),
          side: selected
              ? BorderSide(color: tokens.accent, width: compact ? 2 : 3)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: compact ? 66 : 108),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 14 : 24,
                vertical: Gaps.sm,
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: compact ? 21 : 30,
                    backgroundColor: selected ? tokens.accent : tokens.raised,
                    foregroundColor: selected
                        ? tokens.onAccent
                        : reachable
                        ? tokens.text
                        : tokens.mutedText,
                    child: Icon(icon, size: compact ? 22 : 32),
                  ),
                  SizedBox(width: compact ? 14 : 24),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: compact ? 3 : 8,
                      children: [
                        Text(
                          name,
                          style: context.type.title(
                            compact ? TitleSize.s17 : TitleSize.s24,
                            weight: FontWeight.w700,
                            color: reachable ? tokens.text : tokens.mutedText,
                          ),
                        ),
                        Text(
                          note,
                          style: context.type.text(
                            compact ? TextSize.s13 : TextSize.s16,
                            weight: FontWeight.w600,
                            color: selected ? tokens.accent : tokens.mutedText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (reachable)
                    SizedBox.square(
                      dimension: compact ? 22 : 28,
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          shape: CircleBorder(
                            side: BorderSide(
                              color: selected
                                  ? tokens.accent
                                  : tokens.mutedText,
                              width: !selected
                                  ? 2
                                  : compact
                                  ? 7
                                  : 9,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
