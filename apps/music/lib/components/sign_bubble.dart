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

/// The raised card of an explanation opened from the sheet.
class HelpBubbleSurface extends StatelessWidget {
  const HelpBubbleSurface({
    super.key,
    required this.padding,
    required this.child,
  });

  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(context.metrics.compact ? 18 : 24);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: const [
          BoxShadow(
            color: Color(0x660B0910),
            offset: Offset(0, 18),
            blurRadius: 44,
          ),
        ],
      ),
      child: Material(
        color: context.tokens.surface,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(padding: padding, child: child),
      ),
    );
  }
}

/// Under an explanation: what can be heard, and the way to the other signs.
class HelpBubbleActions extends StatelessWidget {
  const HelpBubbleActions({
    super.key,
    required this.listen,
    required this.allSigns,
    required this.onListen,
    required this.onAllSigns,
  });

  final String listen;
  final String allSigns;

  /// Null when there is nothing to hear: the button is not there.
  final VoidCallback? onListen;
  final VoidCallback onAllSigns;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return ButtonScale(
      size: compact ? ButtonSize.small : ButtonSize.medium,
      child: Wrap(
        children: [
          if (onListen case final onListen?)
            FilledButton.icon(
              key: const Key('help-listen'),
              onPressed: onListen,
              style: FilledButton.styleFrom(
                padding: EdgeInsets.symmetric(horizontal: compact ? 13 : 16),
              ),
              icon: Icon(Icons.volume_up, size: compact ? 21 : 25),
              label: Text(listen),
            ),
          TextButton(
            key: const Key('help-all-signs'),
            onPressed: onAllSigns,
            // Narrow, so that both stay on one line.
            style: TextButton.styleFrom(
              padding: compact
                  ? const EdgeInsets.only(left: 13, right: 6)
                  : const EdgeInsets.only(left: 22, right: 8),
            ),
            child: Text(allSigns),
          ),
        ],
      ),
    );
  }
}

/// The cross of an explanation.
class HelpBubbleClose extends StatelessWidget {
  const HelpBubbleClose({
    super.key,
    required this.tooltip,
    required this.onPressed,
  });

  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    key: const Key('notation-help-close'),
    onPressed: onPressed,
    tooltip: tooltip,
    icon: Icon(Icons.close, size: 22, color: context.tokens.mutedText),
  );
}

/// The title of an explanation, and its cross.
class HelpBubbleHeader extends StatelessWidget {
  const HelpBubbleHeader({
    super.key,
    required this.title,
    required this.close,
    required this.onClose,
  });

  final String title;
  final String close;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return Padding(
      padding: EdgeInsets.only(bottom: compact ? 0 : 6),
      child: SizedBox(
        height: MediaQuery.textScalerOf(context).scale(compact ? 44 : 48),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  style: context.type.title(
                    compact ? TitleSize.s22 : TitleSize.s30,
                  ),
                ),
              ),
            ),
            Transform.translate(
              offset: const Offset(12, 0),
              child: HelpBubbleClose(tooltip: close, onPressed: onClose),
            ),
          ],
        ),
      ),
    );
  }
}

/// The words of an explanation.
class HelpBubbleText extends StatelessWidget {
  const HelpBubbleText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return Text(
      text,
      style: context.type.text(
        compact ? TextSize.s15 : TextSize.s19,
        height: compact ? 21 / 15 : 27 / 19,
      ),
    );
  }
}

/// An explanation: its title and its cross, its words, and what follows them.
class HelpBubble extends StatelessWidget {
  const HelpBubble({
    super.key,
    required this.title,
    required this.text,
    required this.close,
    required this.onClose,
    required this.gap,
    this.phoneBottom = 14,
    required this.child,
  });

  final String title;
  final String text;
  final String close;
  final VoidCallback onClose;

  /// Between the words and [child].
  final double gap;

  /// Under [child] on a phone.
  final double phoneBottom;
  final Widget child;

  @override
  Widget build(BuildContext context) => HelpBubbleSurface(
    padding: context.metrics.compact
        ? EdgeInsets.fromLTRB(16, 6, 16, phoneBottom)
        : const EdgeInsets.fromLTRB(24, 16, 24, 24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HelpBubbleHeader(title: title, close: close, onClose: onClose),
        HelpBubbleText(text),
        SizedBox(height: gap),
        child,
      ],
    ),
  );
}

/// The arrow over an explanation, towards what it is about.
class HelpBubbleArrow extends StatelessWidget {
  const HelpBubbleArrow({super.key, required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(size: const Size(24, 12), painter: _ArrowPainter(color)),
  );
}

class _ArrowPainter extends CustomPainter {
  const _ArrowPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()..addPolygon([
      Offset(size.width / 2, 0),
      Offset(0, size.height),
      Offset(size.width, size.height),
    ], true),
    Paint()..color = color,
  );

  @override
  bool shouldRepaint(_ArrowPainter old) => old.color != color;
}

/// The explanation of a sign of the sheet, under it or above it.
///
/// Drawings: `Refonte-bulle-signe-*`, `Refonte-batterie-bulle-signe-*`.
class SignBubble extends StatelessWidget {
  const SignBubble({
    super.key,
    required this.title,
    required this.text,
    required this.listen,
    required this.allSigns,
    required this.close,
    required this.onListen,
    required this.onAllSigns,
    required this.onClose,
  });

  final String title;
  final String text;
  final String listen;
  final String allSigns;
  final String close;
  final VoidCallback? onListen;
  final VoidCallback onAllSigns;
  final VoidCallback onClose;

  static double widthOf(BuildContext context) =>
      context.metrics.compact ? 330 : 420;

  @override
  Widget build(BuildContext context) => HelpBubble(
    title: title,
    text: text,
    close: close,
    onClose: onClose,
    gap: context.metrics.compact ? 14 : 36,
    child: HelpBubbleActions(
      listen: listen,
      allSigns: allSigns,
      onListen: onListen,
      onAllSigns: onAllSigns,
    ),
  );
}

/// The ring around a sign that is explained, and the arrow of its bubble.
class SignMarkPainter extends CustomPainter {
  const SignMarkPainter({
    required this.ringed,
    required this.ring,
    required this.bubble,
    required this.under,
    required this.gap,
  });

  /// The sign and the space around it.
  final Rect ringed;
  final Color ring;
  final Color bubble;

  /// Whether the bubble is under the sign, above it otherwise.
  final bool under;

  /// Between the ring and the bubble.
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = RRect.fromRectAndRadius(
      ringed,
      Radius.circular(ringed.shortestSide / 2),
    );
    canvas
      ..drawRRect(shape, Paint()..color = ring.withValues(alpha: .12))
      ..drawRRect(
        shape,
        Paint()
          ..color = ring
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    final base = under ? ringed.bottom + gap + 1 : ringed.top - gap - 1;
    final x = ringed.center.dx;
    canvas.drawPath(
      Path()..addPolygon([
        Offset(x, base + (under ? -12 : 12)),
        Offset(x - 12, base),
        Offset(x + 12, base),
      ], true),
      Paint()..color = bubble,
    );
  }

  @override
  bool shouldRepaint(SignMarkPainter old) =>
      old.ringed != ringed ||
      old.ring != ring ||
      old.bubble != bubble ||
      old.under != under ||
      old.gap != gap;
}
