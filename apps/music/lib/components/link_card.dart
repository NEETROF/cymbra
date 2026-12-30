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
import 'text_height.dart';

/// A card that opens a page: what it says on the left, where it goes on the
/// right.
///
/// Drawings: `Refonte-bilan-*` (the ranking), `Refonte-partiel-bilan-*`.
class LinkCard extends StatelessWidget {
  const LinkCard({
    super.key,
    required this.icon,
    required this.label,
    required this.action,
    required this.onPressed,
    this.actionIcon,
  });

  final IconData icon;

  /// Empty while there is nothing to say yet.
  final String label;
  final String action;

  /// In place of the words of [action], where they do not fit.
  final IconData? actionIcon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    return Material(
      color: tokens.surface,
      borderRadius: BorderRadius.circular(compact ? 14 : 18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: Container(
          height: heightForText(context, compact ? CymbraMetrics.touch : 60),
          padding: EdgeInsets.symmetric(horizontal: compact ? 14 : 18),
          child: Row(
            spacing: 12,
            children: [
              Icon(icon, size: compact ? 20 : 24, color: tokens.accent),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.text(
                    compact ? TextSize.s14 : TextSize.s16,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
              if (actionIcon case final icon?)
                Icon(
                  icon,
                  size: 20,
                  color: tokens.accent,
                  semanticLabel: action,
                )
              else
                Text(
                  action,
                  style: context.type.text(
                    compact ? TextSize.s13 : TextSize.s15,
                    weight: FontWeight.w600,
                    color: tokens.accent,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
