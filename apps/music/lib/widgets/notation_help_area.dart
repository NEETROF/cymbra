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
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/gen/app_localizations.dart';
import '../notation/notation_help_content.dart';
import '../painters/staff_hit_index.dart';
import '../state/drum_kit.dart';
import '../state/notation_help_notifier.dart';
import '../state/sign_player.dart';
import '../theme/cymbra_metrics.dart';
import 'coach_target.dart';
import 'kit_piece_labels.dart';
import 'ornament_help.dart';
import 'sign_help.dart';

/// Wraps a staff renderer (the scrolling player staff or the engraved partition)
/// to make its symbols long-pressable for help (change: add-notation-help, D3).
///
/// It owns one [StaffHitIndex] for the lifetime of the area — handed to the
/// painter through [builder] so the painter refills it every frame — and adds a
/// [LongPressGestureRecognizer] over the canvas. On a long-press it resolves the
/// symbol under the finger and opens a help bubble (via
/// [notationHelpBubbleControllerProvider]); [onExplain] lets the screen pause the piece. It does
/// not claim taps or drags, so scrubbing is unaffected. The gesture is only wired
/// when [enabled] (off for the in-card preview, which is not interactive).
class NotationHelpArea extends ConsumerStatefulWidget {
  const NotationHelpArea({
    super.key,
    required this.builder,
    this.enabled = true,
    this.drumLanes,
    this.onExplain,
    this.measureOf,
    this.moving = false,
  });

  /// Builds the canvas child, receiving the hit index to give the painter.
  final Widget Function(BuildContext context, StaffHitIndex hitIndex) builder;

  /// Whether the long-press help is active. When false the child is returned as
  /// is (no gesture, no bubble).
  final bool enabled;

  /// The kit layout when the staff being explained is a PERCUSSION one — non
  /// null is what switches the help to the kit's vocabulary. Passed in by the
  /// screen that knows the score rather than read from the player here: this
  /// widget explains a staff, it does not follow playback.
  final List<DrumLane>? drumLanes;

  /// Called when an explanation opens: the piece pauses, the time to read it.
  final VoidCallback? onExplain;

  /// The played bar a sign is in, null when it cannot be heard. Asked when the
  /// sign is pressed.
  final int? Function(StaffHitEntry sign, StaffHitIndex signs)? measureOf;

  /// Whether the piece runs under the explanation.
  final bool moving;

  @override
  ConsumerState<NotationHelpArea> createState() => _NotationHelpAreaState();
}

class _NotationHelpAreaState extends ConsumerState<NotationHelpArea> {
  final StaffHitIndex _hits = StaffHitIndex();

  // The bubble needs no clean-up: its provider is autoDispose and this area is
  // its only watcher, so leaving the screen resets it to "no bubble".

  late final CoachTargetRegistry _registry;

  @override
  void initState() {
    super.initState();
    _registry = ref.read(coachTargetRegistryProvider);
    if (widget.enabled) _registry.signRect = _signRect;
  }

  @override
  void dispose() {
    if (_registry.signRect == _signRect) _registry.signRect = null;
    super.dispose();
  }

  /// The signs the guided tour shows, the ones a beginner stops at first.
  static const _telling = [
    SymbolKind.rest,
    SymbolKind.dynamics,
    SymbolKind.accidental,
    SymbolKind.tuplet,
    SymbolKind.timeSignature,
    SymbolKind.clef,
  ];

  Rect? _signRect() {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    final area = Offset.zero & box.size;
    for (final kind in _telling) {
      final found = _hits.entries
          .where(
            (e) =>
                e.descriptor.kind == kind &&
                area.contains(e.region.topLeft) &&
                area.contains(e.region.bottomRight),
          )
          .map((e) => e.region);
      if (found.isEmpty) continue;
      final first = found.reduce((a, b) => b.left < a.left ? b : a);
      return first
          .inflate(context.metrics.compact ? 6 : 14)
          .shift(box.localToGlobal(Offset.zero));
    }
    return null;
  }

  Size get _areaSize {
    final box = context.findRenderObject();
    return box is RenderBox && box.hasSize ? box.size : Size.zero;
  }

  void _onLongPressStart(LongPressStartDetails details) {
    final controller = ref.read(notationHelpBubbleControllerProvider.notifier);
    final entry = _hits.entryAt(details.localPosition);
    if (entry == null) {
      controller.dismiss();
      return;
    }
    widget.onExplain?.call();
    controller.show(
      entry.descriptor,
      details.localPosition,
      _areaSize,
      region: entry.region,
      measure: widget.measureOf?.call(entry, _hits),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.builder(context, _hits);

    final bubble = ref.watch(notationHelpBubbleControllerProvider);
    final child = GestureDetector(
      // Long-press only: taps and drags fall through to the canvas / scroll view,
      // so playing and scrubbing keep working while help is available.
      // The signs are drawn: the glossary is what can be read aloud.
      excludeFromSemantics: true,
      onLongPressStart: _onLongPressStart,
      child: widget.builder(context, _hits),
    );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        if (bubble?.descriptor case OrnamentSymbol(:final ornament))
          OrnamentHelp(
            ornament: ornament,
            sign: bubble!.region,
            onClose: ref
                .read(notationHelpBubbleControllerProvider.notifier)
                .dismiss,
          )
        else if (bubble != null)
          _explained(context, bubble),
      ],
    );
  }

  Widget _explained(BuildContext context, NotationHelpBubbleState bubble) {
    final l10n = AppLocalizations.of(context);
    final style = notationNameStyle(Localizations.localeOf(context));
    // On a percussion score the help speaks the kit's vocabulary: the symbol
    // index is the same, what a symbol MEANS is not.
    final lanes = widget.drumLanes;
    final help = notationHelpFor(
      l10n,
      bubble.descriptor,
      solfege: style.solfege,
      frenchRe: style.frenchRe,
      drumPieceName: lanes == null
          ? null
          : (gm) {
              if (kKickGmNumbers.contains(gm)) return l10n.kitPieceKick;
              final lane = laneIndexOf(lanes, gm);
              return lane == null ? '' : kitPieceLabel(l10n, lanes[lane]);
            },
    );

    final measure = bubble.measure;
    return SignHelp(
      // Pressed again elsewhere, it opens anew.
      key: ValueKey(bubble),
      help: help,
      region: bubble.region,
      pressed: bubble.anchor,
      moving: widget.moving,
      onListen: measure == null
          ? null
          : () => ref.read(signPlayerProvider.notifier).playMeasure(measure),
      onClose: ref.read(notationHelpBubbleControllerProvider.notifier).dismiss,
    );
  }
}
