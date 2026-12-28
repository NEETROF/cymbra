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

import '../components/ornament_explanation.dart';
import '../l10n/gen/app_localizations.dart';
import '../notation/ornament_copy.dart';
import '../painters/notation_palette.dart';
import '../screens/notation_glossary_screen.dart';
import '../state/new_ornaments.dart';
import '../state/note_ornament.dart';
import '../state/player_preferences.dart';
import '../state/sign_player.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/redesign_theme.dart';
import 'reading_aid.dart';

OrnamentWords _wordsOf(AppLocalizations l10n) => (
  easier: l10n.ornamentEasier,
  understood: l10n.ornamentUnderstood,
  allSigns: l10n.ornamentAllSigns,
  close: l10n.notationHelpClose,
);

OrnamentCopy _copyOf(BuildContext context, NoteOrnament ornament) {
  final naming = namingConventionOf(context);
  return ornamentCopy(
    AppLocalizations.of(context),
    ornament,
    solfege: naming.solfege,
    frenchRe: naming.frenchRe,
  );
}

String _nameOf(BuildContext context, OrnamentNote note) {
  final naming = namingConventionOf(context);
  return ornamentNoteName(
    note,
    solfege: naming.solfege,
    frenchRe: naming.frenchRe,
  );
}

/// Over the player, the signs of the piece that were never explained. Nothing
/// under it can be reached: the piece starts once it is closed.
class NewOrnamentsWindow extends ConsumerWidget {
  const NewOrnamentsWindow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final waiting = ref.watch(newOrnamentsProvider);
    if (waiting.isEmpty) return const SizedBox.shrink();
    // Watched so that the sound lasts as long as the window.
    ref.watch(signPlayerProvider);
    final l10n = AppLocalizations.of(context);
    final shown = waiting.take(NewOrnaments.atOnce).toList();
    return BlockSemantics(
      child: Stack(
        fit: StackFit.expand,
        children: [
          ModalBarrier(dismissible: false, color: context.tokens.scrim),
          SafeArea(
            minimum: const EdgeInsets.all(Gaps.lg),
            child: Center(
              child: Semantics(
                scopesRoute: true,
                namesRoute: true,
                explicitChildNodes: true,
                child: OrnamentWindow(
                  // The next ones are read from the top.
                  key: ValueKey(shown.first.kind),
                  title: l10n.ornamentNewSigns(shown.length),
                  ornaments: shown,
                  copyOf: (ornament) => _copyOf(context, ornament),
                  nameOf: (note) => _nameOf(context, note),
                  words: _wordsOf(l10n),
                  onListen: ref.read(signPlayerProvider.notifier).playOrnament,
                  onUnderstood: ref
                      .read(newOrnamentsProvider.notifier)
                      .understood,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The explanation of [ornament], over the whole screen: it is taller than the
/// sheet of a phone. In the theme of the app, not in that of the sheet.
class OrnamentHelp extends StatefulWidget {
  const OrnamentHelp({
    super.key,
    required this.ornament,
    required this.sign,
    required this.onClose,
  });

  final NoteOrnament ornament;

  /// Where the sign is in the sheet, which this widget is laid over.
  final Rect sign;
  final VoidCallback onClose;

  @override
  State<OrnamentHelp> createState() => _OrnamentHelpState();
}

class _OrnamentHelpState extends State<OrnamentHelp> {
  // One for each opening: a controller does not show again once unmounted.
  final _portal = OverlayPortalController()..show();

  @override
  Widget build(BuildContext context) => OverlayPortal(
    controller: _portal,
    overlayChildBuilder: (overlay) {
      // The sheet does not move while its piece is paused.
      final sheet = context.findAncestorRenderObjectOfType<RenderBox>()!;
      final screen = Overlay.of(overlay).context.findRenderObject();
      return RedesignTheme(
        child: _OrnamentHelpOverlay(
          ornament: widget.ornament,
          sign: MatrixUtils.transformRect(
            sheet.getTransformTo(screen),
            widget.sign,
          ),
          onClose: widget.onClose,
        ),
      );
    },
  );
}

/// The bubble beside its [sign].
class _OrnamentHelpOverlay extends ConsumerWidget {
  const _OrnamentHelpOverlay({
    required this.ornament,
    required this.sign,
    required this.onClose,
  });

  final NoteOrnament ornament;

  /// Where the sign is on the screen.
  final Rect sign;
  final VoidCallback onClose;

  static const double _margin = 8;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(signPlayerProvider);
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final tokens = context.tokens;
    final theme = ref.watch(
      playerPreferencesProvider.select((p) => p.notationTheme),
    );
    final radius = OrnamentMarkPainter.radiusOf(sign, compact: compact);
    return LayoutBuilder(
      builder: (context, box) {
        final width = math.min(
          OrnamentBubble.widthOf(context),
          box.maxWidth - 2 * _margin,
        );
        final gap = radius + (compact ? 12 : 43);
        final after = box.maxWidth - _margin - sign.center.dx - radius;
        final before = sign.center.dx - radius - _margin;
        // Room for the arrow at least.
        final side = after >= width + 14
            ? OrnamentBubbleSide.right
            : before >= width + 14
            ? OrnamentBubbleSide.left
            : OrnamentBubbleSide.under;
        final left = switch (side) {
          OrnamentBubbleSide.right => math.min(
            sign.center.dx + gap,
            box.maxWidth - _margin - width,
          ),
          OrnamentBubbleSide.left => math.max(
            _margin,
            sign.center.dx - gap - width,
          ),
          OrnamentBubbleSide.under => (sign.center.dx - width / 2).clamp(
            _margin,
            box.maxWidth - _margin - width,
          ),
        }.toDouble();
        return Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(behavior: HitTestBehavior.opaque, onTap: onClose),
            CustomSingleChildLayout(
              delegate: _BesideSign(
                left: left,
                width: width,
                top: side == OrnamentBubbleSide.under
                    ? sign.center.dy + radius + 12
                    : sign.center.dy - OrnamentBubble.signLineOf(context),
                margin:
                    MediaQuery.paddingOf(context) +
                    const EdgeInsets.symmetric(vertical: _margin),
              ),
              child: OrnamentBubble(
                ornament: ornament,
                copy: _copyOf(context, ornament),
                nameOf: (note) => _nameOf(context, note),
                words: _wordsOf(l10n),
                onListen: () => ref
                    .read(signPlayerProvider.notifier)
                    .playOrnament(ornament),
                onAllSigns: () {
                  onClose();
                  openNotationGlossary(context);
                },
                onClose: onClose,
              ),
            ),
            IgnorePointer(
              child: CustomPaint(
                painter: OrnamentMarkPainter(
                  sign: sign.center,
                  radius: radius,
                  ring: NotationPalette.drawn(theme, tokens).accent,
                  bubble: tokens.surface,
                  arrowX: side == OrnamentBubbleSide.right
                      ? left
                      : left + width,
                  side: side,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _BesideSign extends SingleChildLayoutDelegate {
  _BesideSign({
    required this.left,
    required this.top,
    required this.width,
    required this.margin,
  });

  final double left;
  final double top;
  final double width;
  final EdgeInsets margin;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(
        minWidth: width,
        maxWidth: width,
        maxHeight: math.max(0, constraints.maxHeight - margin.vertical),
      );

  @override
  Offset getPositionForChild(Size size, Size childSize) => Offset(
    left,
    top.clamp(
      margin.top,
      math.max(margin.top, size.height - margin.bottom - childSize.height),
    ),
  );

  @override
  bool shouldRelayout(_BesideSign old) =>
      old.left != left ||
      old.top != top ||
      old.width != width ||
      old.margin != margin;
}
