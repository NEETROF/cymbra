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

import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'buttons.dart';

/// One of several choices, on its own card, with what it means.
///
/// Drawings: `Refonte-choix-clavier-*`, `Refonte-choix-sortie-*`,
/// `Refonte-batterie-choix-batterie-*`.
class ChoiceCard extends StatelessWidget {
  const ChoiceCard({
    super.key,
    required this.icon,
    required this.title,
    required this.detail,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? detail;
  final bool selected;

  /// Null for a choice that cannot be made now; [detail] says why.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(compact ? 14 : 18),
      side: selected
          ? BorderSide(color: tokens.accent, width: 2)
          : BorderSide.none,
    );
    return MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        checked: selected,
        enabled: onTap != null,
        child: Material(
          color: selected ? tokens.accentSoft : tokens.raised,
          shape: shape,
          child: InkWell(
            customBorder: shape,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: compact ? 56 : 76),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  compact ? 15 : 20,
                  Gaps.sm,
                  compact ? 12 : 17,
                  Gaps.sm,
                ),
                child: Row(
                  children: [
                    Icon(
                      icon,
                      size: compact ? 22 : 28,
                      color: selected ? tokens.accent : tokens.mutedText,
                    ),
                    SizedBox(width: compact ? 11 : 18),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: compact ? 0 : 2,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.type.text(
                              compact ? TextSize.s14 : TextSize.s17,
                              weight: FontWeight.w600,
                              color: onTap == null
                                  ? tokens.mutedText
                                  : tokens.text,
                            ),
                          ),
                          if (detail case final detail?)
                            Text(
                              detail,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: context.type.muted(
                                compact ? TextSize.s12 : TextSize.s15,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (selected)
                      Icon(
                        Icons.check,
                        size: compact ? 20 : 26,
                        color: tokens.accent,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What a choice brings with it, and the button that settles it.
///
/// Drawings: `Refonte-choix-sortie-*`.
class AdviceCard extends StatelessWidget {
  const AdviceCard({
    super.key,
    required this.text,
    required this.action,
    required this.onAction,
  });

  final String text;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return Material(
      color: context.tokens.raised,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(compact ? 14 : 18),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          compact ? 14 : 20,
          compact ? 10 : 18,
          compact ? 14 : 20,
          compact ? 10 : 16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: compact ? 12 : 34,
          children: [
            Text(
              text,
              style: context.type.text(
                compact ? TextSize.s13 : TextSize.s16,
                height: compact ? 1.4 : 1.5,
              ),
            ),
            ButtonScale(
              size: compact ? ButtonSize.small : ButtonSize.medium,
              child: FilledButton(onPressed: onAction, child: Text(action)),
            ),
          ],
        ),
      ),
    );
  }
}
