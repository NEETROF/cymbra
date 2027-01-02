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

/// Opens [builder]'s dialog over the veil of the theme of [context].
Future<T?> showCymbraDialog<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) => showDialog<T>(
  context: context,
  barrierColor: context.tokens.scrim,
  builder: builder,
);

/// A question or a message: title, text, then the actions at the end of the
/// line, the one that changes something last.
///
/// Drawings: `Refonte-supprimer-compte-*`, `Refonte-deconnexion-partout-*`.
class MessageDialog extends StatelessWidget {
  const MessageDialog({
    super.key,
    required this.title,
    required this.text,
    required this.actions,
    this.note,
  });

  final String title;
  final String text;

  /// What the player must know before choosing, in the stronger colour.
  final String? note;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final metrics = context.metrics;
    final compact = metrics.compact;
    final size = compact ? TextSize.s15 : TextSize.s18;
    final height = compact ? 1.4 : 1.5;
    return Dialog(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: metrics.dialogWidth),
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: metrics.dialogPadding,
            vertical: compact ? 20 : 32,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: context.type.title(
                  compact ? TitleSize.s24 : TitleSize.s34,
                ),
              ),
              SizedBox(height: compact ? 5 : 10),
              Text(text, style: context.type.muted(size, height: height)),
              if (note case final note?) ...[
                SizedBox(height: compact ? 15 : 37),
                Text(
                  note,
                  style: context.type.text(
                    size,
                    weight: FontWeight.w600,
                    height: height,
                  ),
                ),
              ],
              SizedBox(height: compact ? 34 : 43),
              ButtonScale(
                size: ButtonSize.large,
                side: compact ? 28 : 32,
                child: OverflowBar(
                  alignment: MainAxisAlignment.end,
                  overflowAlignment: OverflowBarAlignment.end,
                  spacing: Gaps.md,
                  overflowSpacing: Gaps.sm,
                  children: actions,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
