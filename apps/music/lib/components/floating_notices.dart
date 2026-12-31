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

/// Says for a moment that something is done. The pill takes the text colour of
/// the page, as [ReminderPill] does.
///
/// Drawings: `Refonte-donnees-effacees-*`.
class DonePill extends StatelessWidget {
  const DonePill(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Material(
        color: tokens.text,
        elevation: 12,
        shadowColor: tokens.shadow,
        shape: const StadiumBorder(),
        child: Padding(
          padding: compact
              ? const EdgeInsets.symmetric(horizontal: 16, vertical: 13)
              : const EdgeInsets.symmetric(horizontal: 22, vertical: 17),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: compact ? 10 : 12,
            children: [
              Icon(
                Icons.check,
                size: compact ? 20 : 24,
                color: tokens.background,
              ),
              Flexible(
                child: Text(
                  text,
                  style: context.type.text(
                    compact ? TextSize.s14 : TextSize.s17,
                    weight: FontWeight.w600,
                    color: tokens.background,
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

/// A reminder in the line of the title of the home, in the opposite colours of the
/// theme.
///
/// Drawings: `Refonte-serie-rappel-*`.
class ReminderPill extends StatelessWidget {
  const ReminderPill({
    super.key,
    required this.icon,
    required this.text,
    required this.actionLabel,
    required this.onAction,
    required this.onClose,
  });

  final IconData icon;
  final String text;
  final String actionLabel;

  /// Null hides the button.
  final VoidCallback? onAction;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final metrics = context.metrics;
    final compact = metrics.compact;
    // The pill takes the text colour of the page, so its flame takes the accent
    // of the other theme. The button is the ink one in both.
    final flame = tokens.brightness == Brightness.dark
        ? tokens.onPaper.accent
        : CymbraTokens.dark.accent;
    return Semantics(
      container: true,
      liveRegion: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: compact ? 474 : 700,
          minHeight: compact ? 40 : 56,
        ),
        child: Material(
          color: tokens.text,
          shape: const StadiumBorder(),
          child: Padding(
            padding: EdgeInsets.fromLTRB(compact ? 11 : 18, 0, 0, 0),
            child: Row(
              children: [
                Icon(icon, size: compact ? 22 : 28, color: flame),
                SizedBox(width: compact ? 6 : 10),
                Expanded(
                  child: Text(
                    text,
                    style: context.type.title(
                      compact ? TitleSize.s14 : TitleSize.s18,
                      weight: FontWeight.w600,
                      color: tokens.background,
                    ),
                  ),
                ),
                SizedBox(width: compact ? Gaps.xs : Gaps.sm),
                if (onAction != null)
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      minWidth: compact ? 76 : 108,
                      maxHeight: compact ? 40 : double.infinity,
                    ),
                    child: FilledButton(
                      onPressed: onAction,
                      style: cymbraButtonStyle(
                        tokens,
                        metrics,
                        size: ButtonSize.reminder,
                        background: tokens.onPaper.accent,
                        foreground: tokens.onPaper.onAccent,
                      ),
                      child: Text(actionLabel),
                    ),
                  ),
                if (!compact) const SizedBox(width: Gaps.sm),
                SizedBox.square(
                  dimension: compact ? 40 : 48,
                  child: _Close(onClose, color: tokens.background),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A message received while the app is open, at the top of any screen.
///
/// It may sit above the navigator, where there is no room for a tooltip.
///
/// Drawings: `Refonte-notification-*`.
class FloatingNotice extends StatelessWidget {
  const FloatingNotice({
    super.key,
    required this.icon,
    required this.title,
    required this.text,
    required this.onTap,
    required this.onClose,
    this.actionLabel,
    this.closeKey,
  });

  final IconData icon;
  final String title;
  final String text;
  final String? actionLabel;
  final VoidCallback onTap;
  final VoidCallback onClose;
  final Key? closeKey;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(compact ? 18 : 24),
      side: BorderSide(color: tokens.line),
    );
    return Semantics(
      container: true,
      liveRegion: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: compact ? 500 : 690,
          minHeight: compact ? 64 : 84,
        ),
        child: Material(
          color: tokens.raised,
          elevation: 12,
          shadowColor: tokens.shadow,
          shape: shape,
          child: InkWell(
            customBorder: shape,
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.fromLTRB(compact ? 12 : 18, 8, 4, 8),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: compact ? 20 : 25,
                    backgroundColor: tokens.accentSoft,
                    child: Icon(
                      icon,
                      size: compact ? 23 : 28,
                      color: tokens.accent,
                    ),
                  ),
                  SizedBox(width: compact ? 12 : 16),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (title.isNotEmpty)
                          Text(
                            title,
                            style: context.type.title(
                              compact ? TitleSize.s16 : TitleSize.s20,
                              weight: FontWeight.w700,
                            ),
                          ),
                        if (text.isNotEmpty)
                          Text(
                            text,
                            style: context.type.muted(
                              compact ? TextSize.s13 : TextSize.s16,
                              height: 1.3,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (actionLabel case final label?) ...[
                    const SizedBox(width: Gaps.sm),
                    ButtonScale(
                      size: ButtonSize.small,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minWidth: compact ? 84 : 100,
                        ),
                        child: FilledButton(
                          onPressed: onTap,
                          child: Text(label),
                        ),
                      ),
                    ),
                  ],
                  _Close(onClose, key: closeKey, color: tokens.mutedText),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Close extends StatelessWidget {
  const _Close(this.onPressed, {super.key, required this.color});

  final VoidCallback onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onPressed,
    icon: Icon(
      Icons.close,
      color: color,
      semanticLabel: MaterialLocalizations.of(context).closeButtonTooltip,
    ),
  );
}
