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

/// A question about something one can see: its picture above, or on the left on
/// a phone, then the title, the text, [children] and the actions.
///
/// Drawings: `Refonte-sons-debloquer-*`, `Refonte-batterie-sons-debloquer-*`.
class PictureWindow extends StatelessWidget {
  const PictureWindow({
    super.key,
    required this.picture,
    required this.title,
    required this.text,
    required this.children,
    required this.actions,
    this.leading,
  });

  final CustomPainter picture;
  final String title;
  final String? text;
  final List<Widget> children;

  /// An action apart from the others, at the start of their line.
  final Widget? leading;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final painted = CustomPaint(
      painter: picture,
      child: const SizedBox.expand(),
    );
    final words = SingleChildScrollView(
      padding: compact
          ? const EdgeInsets.fromLTRB(24, 27, 24, 8)
          : const EdgeInsets.fromLTRB(36, 26, 36, Gaps.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: compact
                ? _PhoneTitle(title)
                : Text(title, style: context.type.title(TitleSize.s34)),
          ),
          if (text case final text?)
            Padding(
              padding: EdgeInsets.only(top: compact ? 3 : 4),
              child: Text(
                text,
                style: context.type.muted(
                  compact ? TextSize.s14 : TextSize.s15,
                  weight: FontWeight.w500,
                ),
              ),
            ),
          SizedBox(height: compact ? 10 : 15),
          ...children,
        ],
      ),
    );
    final bar = Padding(
      padding: compact
          ? const EdgeInsets.fromLTRB(24, 0, 24, 24)
          : const EdgeInsets.fromLTRB(24, 0, 36, 36),
      child: Row(
        children: [
          ?leading,
          Expanded(
            child: OverflowBar(
              alignment: MainAxisAlignment.end,
              overflowAlignment: OverflowBarAlignment.end,
              spacing: 10,
              overflowSpacing: Gaps.sm,
              children: actions,
            ),
          ),
        ],
      ),
    );
    final content = Column(
      children: [
        if (!compact) SizedBox(height: 190, child: painted),
        Expanded(child: words),
        bar,
      ],
    );
    return Dialog(
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: compact
            ? const BoxConstraints(maxWidth: 660, maxHeight: 300)
            : const BoxConstraints(maxWidth: 620, maxHeight: 512),
        child: compact
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(width: 276, child: painted),
                  Expanded(child: content),
                ],
              )
            : content,
      ),
    );
  }
}

/// The title on a phone: one size smaller when it would take two lines, as in
/// `Refonte-batterie-sons-debloquer-mobile`.
class _PhoneTitle extends StatelessWidget {
  const _PhoneTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final usual = context.type.title(TitleSize.s24);
      final line = TextPainter(
        text: TextSpan(text: title, style: usual),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        locale: Localizations.maybeLocaleOf(context),
      )..layout();
      final fits = line.width <= constraints.maxWidth;
      line.dispose();
      return Text(
        title,
        style: fits ? usual : context.type.title(TitleSize.s21),
      );
    },
  );
}

/// An action that weighs less than the others of a window, in the colour of the
/// text. On a phone it lines up with the text above it.
///
/// Drawings: `Refonte-sons-debloquer-*` ("Écouter", "L’écouter d’abord").
class QuietAction extends StatelessWidget {
  const QuietAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final metrics = context.metrics;
    final size = metrics.compact ? ButtonSize.small : ButtonSize.medium;
    return TextButton.icon(
      style:
          cymbraButtonStyle(
            tokens,
            metrics,
            size: size,
            background: Colors.transparent,
            foreground: tokens.text,
          ).copyWith(
            iconSize: WidgetStatePropertyAll(metrics.compact ? 22 : 24),
            padding: WidgetStatePropertyAll(
              EdgeInsets.only(
                left: metrics.compact ? 0 : Gaps.md,
                right: Gaps.md,
              ),
            ),
            textStyle: WidgetStatePropertyAll(
              context.type.text(
                metrics.compact ? TextSize.s15 : TextSize.s16,
                weight: FontWeight.w600,
              ),
            ),
          ),
      onPressed: onPressed,
      icon: Icon(icon),
      label: Text(label),
    );
  }
}
