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
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../components/sign_bubble.dart';
import '../l10n/gen/app_localizations.dart';
import '../notation/notation_help_content.dart';
import '../painters/notation_palette.dart';
import '../screens/notation_glossary_screen.dart';
import '../state/player_preferences.dart';
import '../state/sign_player.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import 'sheet_help_overlay.dart';

/// The explanation of a sign of the sheet, near it.
class SignHelp extends ConsumerWidget {
  const SignHelp({
    super.key,
    required this.help,
    required this.region,
    required this.pressed,
    required this.moving,
    required this.onListen,
    required this.onClose,
  });

  final NotationHelp help;

  /// Where the sign is in the sheet, and where the finger was.
  final Rect region;
  final Offset pressed;

  /// Whether the piece runs: the sign is no longer where it was pressed, so
  /// nothing points to it.
  final bool moving;

  /// Null when there is nothing to hear.
  final VoidCallback? onListen;
  final VoidCallback onClose;

  /// The part of a long sign, such as a bar line, that is ringed.
  static Rect _near(Rect region, Offset pressed, double most) {
    (double, double) along(double from, double to, double at) {
      if (to - from <= most) return (from, to);
      final start = (at - most / 2).clamp(from, to - most);
      return (start, start + most);
    }

    final (left, right) = along(region.left, region.right, pressed.dx);
    final (top, bottom) = along(region.top, region.bottom, pressed.dy);
    return Rect.fromLTRB(left, top, right, bottom);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watched so that the sound lasts as long as the bubble.
    ref.watch(signPlayerProvider);
    final notation = ref.watch(
      playerPreferencesProvider.select((p) => p.notationTheme),
    );
    return SheetHelpOverlay(
      builder: (context, sheet) {
        final l10n = AppLocalizations.of(context);
        final compact = context.metrics.compact;
        final tokens = context.tokens;
        final ringed = _near(
          region,
          pressed,
          compact ? 60 : 100,
        ).inflate(compact ? 7.5 : 11).shift(sheet.topLeft);
        final gap = compact ? 11.0 : 17.0;
        return LayoutBuilder(
          builder: (context, box) {
            final edges = MediaQuery.paddingOf(context);
            final side = compact ? 12.0 : 28.0;
            final width = math.min(
              SignBubble.widthOf(context),
              box.maxWidth - edges.horizontal - 2 * side,
            );
            final left = (ringed.center.dx - (compact ? 60 : 90)).clamp(
              edges.left + side,
              box.maxWidth - edges.right - side - width,
            );
            return Stack(
              fit: StackFit.expand,
              children: [
                // The controls stay within reach; the sheet only closes it.
                Listener(
                  behavior: HitTestBehavior.translucent,
                  onPointerDown: (_) => onClose(),
                ),
                Positioned.fromRect(
                  rect: sheet,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onClose,
                  ),
                ),
                CustomMultiChildLayout(
                  delegate: _NearSign(
                    ringed: ringed,
                    gap: gap,
                    left: left,
                    width: width,
                    margin: edges + const EdgeInsets.symmetric(vertical: 8),
                  ),
                  children: [
                    LayoutId(
                      id: _Part.bubble,
                      child: SignBubble(
                        title: help.title,
                        text: help.body,
                        listen: l10n.notationHelpListen,
                        allSigns: l10n.ornamentAllSigns,
                        close: l10n.notationHelpClose,
                        onListen: onListen,
                        onAllSigns: () {
                          onClose();
                          openNotationGlossary(context);
                        },
                        onClose: onClose,
                      ),
                    ),
                    if (!moving)
                      for (final under in [true, false])
                        LayoutId(
                          id: under ? _Part.markAbove : _Part.markBelow,
                          child: IgnorePointer(
                            child: CustomPaint(
                              size: Size.infinite,
                              painter: SignMarkPainter(
                                ringed: ringed,
                                ring: NotationPalette.drawn(
                                  notation,
                                  tokens,
                                ).accent,
                                bubble: tokens.surface,
                                under: under,
                                gap: gap,
                              ),
                            ),
                          ),
                        ),
                  ],
                ),
              ],
            );
          },
        );
      },
    );
  }
}

/// The bubble, and the ring with its arrow on either side of it: only the one on
/// the right side is in sight.
enum _Part { bubble, markAbove, markBelow }

class _NearSign extends MultiChildLayoutDelegate {
  _NearSign({
    required this.ringed,
    required this.gap,
    required this.left,
    required this.width,
    required this.margin,
  });

  final Rect ringed;
  final double gap;
  final double left;
  final double width;
  final EdgeInsets margin;

  @override
  void performLayout(Size size) {
    final bubble = layoutChild(
      _Part.bubble,
      BoxConstraints(
        minWidth: width,
        maxWidth: width,
        maxHeight: math.max(0, size.height - margin.vertical),
      ),
    );
    final lowest = size.height - margin.bottom - bubble.height;
    final below = ringed.bottom + gap;
    final above = ringed.top - gap - bubble.height;
    // Under the sign, or above it, or where there is the most room.
    final under =
        below <= lowest ||
        (above < margin.top && size.height - ringed.bottom >= ringed.top);
    positionChild(
      _Part.bubble,
      Offset(
        left,
        (under ? below : above).clamp(margin.top, math.max(margin.top, lowest)),
      ),
    );
    for (final part in [_Part.markAbove, _Part.markBelow]) {
      if (!hasChild(part)) continue;
      layoutChild(part, BoxConstraints.tight(size));
      final shown = (part == _Part.markAbove) == under;
      positionChild(part, shown ? Offset.zero : Offset(0, size.height * 2));
    }
  }

  @override
  bool shouldRelayout(_NearSign old) =>
      old.ringed != ringed ||
      old.gap != gap ||
      old.left != left ||
      old.width != width ||
      old.margin != margin;
}
