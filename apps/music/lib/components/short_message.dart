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

/// Says for a few seconds, at the bottom, that something was done; [onAction]
/// usually undoes it. With [failed], that it was not.
void showShortMessage(
  BuildContext context,
  String text, {
  bool failed = false,
  String? action,
  VoidCallback? onAction,
}) {
  final theme = Theme.of(context);
  final messenger = ScaffoldMessenger.of(context);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        padding: EdgeInsets.zero,
        behavior: SnackBarBehavior.floating,
        content: Theme(
          data: theme,
          child: Center(
            heightFactor: 1,
            child: ShortMessage(
              text: text,
              failed: failed,
              action: action,
              onAction: onAction == null
                  ? null
                  : () {
                      messenger.hideCurrentSnackBar();
                      onAction();
                    },
            ),
          ),
        ),
      ),
    );
}

/// The ivory pill of [showShortMessage].
///
/// Drawings: `Refonte-message-*`, `Refonte-message-action-*`,
/// `Refonte-son-ajout-*`.
class ShortMessage extends StatelessWidget {
  const ShortMessage({
    super.key,
    required this.text,
    this.failed = false,
    this.action,
    this.onAction,
  });

  final String text;
  final bool failed;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final size = compact ? TextSize.s14 : TextSize.s16;
    // The pill takes the colour of the text, so the action takes the accent of
    // the other theme.
    final accent = tokens.brightness == Brightness.dark
        ? CymbraTokens.light.accent
        : CymbraTokens.dark.accent;
    return Material(
      color: tokens.text,
      shape: const StadiumBorder(),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: compact ? 46 : 58),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: compact ? 16 : 22),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                failed ? Icons.error_outline : Icons.check,
                size: compact ? 20 : 24,
                color: tokens.background,
              ),
              const SizedBox(width: Gaps.md),
              Flexible(
                child: Text(
                  text,
                  style: context.type.text(
                    size,
                    weight: FontWeight.w600,
                    color: tokens.background,
                  ),
                ),
              ),
              if (action case final action?)
                Padding(
                  padding: EdgeInsets.only(left: compact ? 12 : 48),
                  child: TextButton(
                    onPressed: onAction,
                    style: TextButton.styleFrom(
                      foregroundColor: accent,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      textStyle: context.type.text(
                        size,
                        weight: FontWeight.w700,
                      ),
                    ),
                    child: Text(action),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
