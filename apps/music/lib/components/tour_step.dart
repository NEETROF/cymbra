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

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'buttons.dart';

/// One step of a guided tour: everything goes dark except the control shown,
/// and a card next to it says what it is for. Nothing under it can be reached.
///
/// Drawings: `Refonte-visite-*`, `Refonte-batterie-visite-*`.
class TourStep extends StatelessWidget {
  const TourStep({
    super.key,
    required this.target,
    required this.title,
    required this.text,
    required this.progress,
    required this.next,
    required this.onNext,
    this.skip,
    this.onSkip,
  });

  /// Where the control stands in this widget. Without it the card is in the
  /// middle.
  final Rect? target;
  final String title;
  final String text;

  /// "2 of 5".
  final String progress;
  final String next;
  final VoidCallback onNext;
  final String? skip;
  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final spot = target?.inflate(4);
    return BlockSemantics(
      child: LayoutBuilder(
        builder: (context, box) {
          // Wider for an enlarged text: a phone held sideways has the room.
          final width = math.min(
            MediaQuery.textScalerOf(context).scale(compact ? 330 : 430),
            box.maxWidth - 32,
          );
          return Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTap: () {},
                  child: CustomPaint(
                    painter: _SpotPainter(
                      spot: spot,
                      // As dark in both themes: the control must stand out.
                      scrim: CymbraTokens.dark.scrim,
                      ring: tokens.accent,
                      pointer: tokens.surface,
                      pointerGap: compact ? 1 : 7,
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: CustomSingleChildLayout(
                  delegate: _CardLayout(
                    spot: spot,
                    width: width,
                    gap: compact ? 12 : 18,
                    margin: MediaQuery.paddingOf(context),
                  ),
                  child: _card(context),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _card(BuildContext context) {
    final compact = context.metrics.compact;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Material(
        color: context.tokens.surface,
        elevation: 12,
        shadowColor: context.tokens.shadow,
        borderRadius: BorderRadius.circular(compact ? 18 : 24),
        clipBehavior: Clip.antiAlias,
        // Whole: with an enlarged text the title and the buttons alone can be
        // taller than the room beside the control.
        child: SingleChildScrollView(
          padding: compact
              ? const EdgeInsets.fromLTRB(16, 14, 16, 14)
              : const EdgeInsets.fromLTRB(26, 22, 26, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                spacing: Gaps.md,
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        title,
                        style: context.type.title(
                          compact ? TitleSize.s21 : TitleSize.s28,
                        ),
                      ),
                    ),
                  ),
                  Text(
                    progress,
                    style: context.type.muted(
                      compact ? TextSize.s13 : TextSize.s16,
                      weight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              SizedBox(height: compact ? 6 : 10),
              Text(
                text,
                style: context.type.text(
                  compact ? TextSize.s15 : TextSize.s18,
                  height: compact ? 21 / 15 : 26 / 18,
                ),
              ),
              SizedBox(height: compact ? 14 : 24),
              ButtonScale(
                size: compact ? ButtonSize.small : ButtonSize.medium,
                child: Row(
                  children: [
                    Expanded(
                      child: skip == null
                          ? const SizedBox.shrink()
                          : Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton(
                                key: const Key('tour-skip'),
                                onPressed: onSkip,
                                child: Text(
                                  skip!,
                                  style: context.type.muted(
                                    compact ? TextSize.s14 : TextSize.s16,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                    ),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        minWidth: compact ? 120 : 150,
                      ),
                      child: FilledButton(
                        key: const Key('tour-next'),
                        autofocus: true,
                        onPressed: onNext,
                        child: Text(next),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Under the control, or over it when there is more room there; always inside.
class _CardLayout extends SingleChildLayoutDelegate {
  const _CardLayout({
    required this.spot,
    required this.width,
    required this.gap,
    required this.margin,
  });

  final Rect? spot;
  final double width;
  final double gap;
  final EdgeInsets margin;

  static const double _edge = 16;

  bool _below(Size size) =>
      spot == null || size.height - spot!.bottom >= spot!.top;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final size = constraints.biggest;
    final spot = this.spot;
    final room = spot == null
        ? size.height - 2 * _edge
        : (_below(size) ? size.height - spot.bottom : spot.top) - gap - _edge;
    return BoxConstraints(
      minWidth: width,
      maxWidth: width,
      maxHeight: math.max(0, room),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size child) {
    final spot = this.spot;
    if (spot == null) {
      return Offset(
        (size.width - child.width) / 2,
        (size.height - child.height) / 2,
      );
    }
    final left = margin.left + _edge;
    final right = size.width - margin.right - _edge - child.width;
    return Offset(
      (spot.center.dx - child.width / 2).clamp(left, math.max(left, right)),
      _below(size) ? spot.bottom + gap : spot.top - gap - child.height,
    );
  }

  @override
  bool shouldRelayout(_CardLayout old) =>
      old.spot != spot || old.width != width || old.margin != margin;
}

/// The dark veil, the hole over the control, its ring and the point of the card.
class _SpotPainter extends CustomPainter {
  const _SpotPainter({
    required this.spot,
    required this.scrim,
    required this.ring,
    required this.pointer,
    required this.pointerGap,
  });

  final Rect? spot;
  final Color scrim;
  final Color ring;
  final Color pointer;

  /// From the ring to the tip of the point.
  final double pointerGap;

  @override
  void paint(Canvas canvas, Size size) {
    final whole = Path()..addRect(Offset.zero & size);
    final veil = Paint()..color = scrim;
    final spot = this.spot;
    if (spot == null) {
      canvas.drawPath(whole, veil);
      return;
    }
    // Round for a button, only softened along a whole bar.
    final radius = math.min(
      spot.shortestSide / 2,
      spot.width > size.width / 2 ? 10.0 : 32.0,
    );
    final hole = RRect.fromRectAndRadius(spot, Radius.circular(radius));
    canvas
      ..drawPath(
        Path.combine(PathOperation.difference, whole, Path()..addRRect(hole)),
        veil,
      )
      ..drawRRect(
        hole,
        Paint()
          ..color = ring
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    final below = size.height - spot.bottom >= spot.top;
    final tip = below ? spot.bottom + pointerGap : spot.top - pointerGap;
    final base = below ? tip + 12 : tip - 12;
    canvas.drawPath(
      Path()
        ..moveTo(spot.center.dx, tip)
        ..lineTo(spot.center.dx - 12, base)
        ..lineTo(spot.center.dx + 12, base)
        ..close(),
      Paint()..color = pointer,
    );
  }

  @override
  bool shouldRepaint(_SpotPainter old) =>
      old.spot != spot || old.scrim != scrim || old.ring != ring;
}
