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

/// Says where something stands while the player waits or chooses: wider than a
/// question, with an [icon] while it goes on, or a cross when it can be left alone.
///
/// Drawings: `Refonte-deconnexion-{envoi,reste,hors}-*`.
class NoticeDialog extends StatelessWidget {
  const NoticeDialog({
    super.key,
    required this.title,
    required this.text,
    required this.other,
    this.main,
    this.icon,
    this.onClose,
    this.closeLabel,
  });

  final String title;
  final String text;
  final Widget other;

  /// The button that stands out, wider, when there is a choice.
  final Widget? main;
  final IconData? icon;

  /// The cross, when there is one, and what it is called.
  final VoidCallback? onClose;
  final String? closeLabel;

  @override
  Widget build(BuildContext context) {
    final metrics = context.metrics;
    final compact = metrics.compact;
    final side = metrics.dialogPadding;
    return Dialog(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: compact ? 580 : 680),
        child: SingleChildScrollView(
          padding: EdgeInsets.only(bottom: compact ? 20 : 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: compact ? 12 : 30),
              Padding(
                padding: EdgeInsets.only(
                  left: side,
                  right: onClose == null ? side : (compact ? 8 : 20),
                ),
                child: Row(
                  children: [
                    if (icon case final icon?) ...[
                      Icon(
                        icon,
                        size: compact ? 26 : 34,
                        color: context.tokens.accent,
                      ),
                      SizedBox(width: compact ? 12 : 16),
                    ],
                    Expanded(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Semantics(
                            header: true,
                            child: Text(
                              title,
                              style: context.type.title(
                                compact ? TitleSize.s22 : TitleSize.s28,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (onClose != null)
                      Transform.translate(
                        offset: Offset(0, compact ? -2 : -8),
                        child: IconButton(
                          onPressed: onClose,
                          tooltip: closeLabel,
                          iconSize: compact ? 24 : 28,
                          color: context.tokens.mutedText,
                          icon: const Icon(Icons.close),
                        ),
                      ),
                  ],
                ),
              ),
              SizedBox(height: compact ? 2 : 14),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: side),
                child: Text(
                  text,
                  style: context.type.muted(
                    compact ? TextSize.s15 : TextSize.s18,
                    height: compact ? 1.4 : 1.5,
                  ),
                ),
              ),
              // More room where there is a choice to make.
              SizedBox(
                height: compact
                    ? (main == null ? 25 : 44)
                    : (main == null ? 37 : 66),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: side),
                child: ButtonScale(
                  size: ButtonSize.large,
                  side: compact ? 28 : 32,
                  child: OverflowBar(
                    alignment: MainAxisAlignment.end,
                    overflowAlignment: OverflowBarAlignment.end,
                    spacing: Gaps.md,
                    overflowSpacing: Gaps.sm,
                    children: [
                      other,
                      if (main case final main?)
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            minWidth: compact ? 176 : 206,
                          ),
                          child: main,
                        ),
                    ],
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
