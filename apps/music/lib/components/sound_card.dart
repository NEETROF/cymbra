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
import 'points.dart';

/// Height of a [SoundCard] below its picture, at the size of text of [context].
double soundCardBody(BuildContext context) =>
    (context.metrics.compact ? 58 : 68) * soundTextScale(context) +
    CymbraMetrics.touch +
    (context.metrics.compact ? 4 : 12);

/// How much larger than drawn the player reads. Smaller changes nothing.
double soundTextScale(BuildContext context) =>
    math.max(1, MediaQuery.textScalerOf(context).scale(16) / 16);

/// One sound: what it looks like, a button to hear it, its name, and what can
/// be done with it. It takes the height it is given.
///
/// Drawings: `Refonte-sons-*`, `Refonte-batterie-sons-*`.
class SoundCard extends StatelessWidget {
  const SoundCard({
    super.key,
    required this.picture,
    required this.name,
    required this.detail,
    required this.listen,
    required this.footer,
    this.price,
    this.selected = false,
    this.onLongPress,
  });

  final CustomPainter picture;
  final String name;
  final String? detail;
  final Widget listen;

  /// On the picture: a [WaivedPrice].
  final Widget? price;

  /// A [SoundChoice], a button, or a [MissingPoints].
  final Widget footer;

  /// The sound in use, outlined.
  final bool selected;

  /// Also a click of the other button of a mouse.
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final margin = compact ? 12.0 : 16.0;
    final scale = soundTextScale(context);
    final body = soundCardBody(context);
    final radius = BorderRadius.circular(compact ? 14 : 18);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: radius,
          border: selected
              ? Border.all(
                  color: tokens.success,
                  width: 2,
                  strokeAlign: BorderSide.strokeAlignOutside,
                )
              : null,
        ),
        child: Material(
          color: tokens.surface,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onLongPress: onLongPress,
            onSecondaryTap: onLongPress,
            child: Stack(
              children: [
                Positioned.fill(
                  bottom: body,
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: picture,
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
                if (price case final price?)
                  Positioned(
                    left: margin - 4,
                    top: margin - 4,
                    right: margin - 4,
                    child: Align(alignment: Alignment.centerLeft, child: price),
                  ),
                Positioned(
                  left: margin,
                  right: margin,
                  bottom: compact ? 4 : 12,
                  height: CymbraMetrics.touch,
                  child: footer,
                ),
                Positioned(
                  left: margin,
                  right: margin,
                  bottom: body - (compact ? 48 : 58) * scale,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 1,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.title(
                          compact ? TitleSize.s14 : TitleSize.s18,
                          weight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        detail ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.muted(
                          compact ? TextSize.s12 : TextSize.s13,
                          weight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  right: margin - 4,
                  bottom: body - (compact ? -2 : 26),
                  child: listen,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The round button that plays an example, on the edge of the picture.
class SoundListenButton extends StatelessWidget {
  const SoundListenButton({
    super.key,
    required this.label,
    required this.playing,
    required this.onPressed,
  });

  final String label;
  final bool playing;

  /// Null when there is nothing to hear.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final ring = context.metrics.compact ? 3.0 : 4.0;
    return Container(
      margin: EdgeInsets.all(4 - ring),
      decoration: BoxDecoration(color: tokens.surface, shape: BoxShape.circle),
      padding: EdgeInsets.all(ring),
      child: IconButton(
        tooltip: label,
        padding: EdgeInsets.zero,
        style: IconButton.styleFrom(
          fixedSize: const Size.square(CymbraMetrics.touch),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          backgroundColor: tokens.raised,
          disabledBackgroundColor: tokens.raised,
        ),
        icon: Icon(
          playing ? Icons.stop_rounded : Icons.play_arrow_rounded,
          size: 26,
        ),
        onPressed: onPressed,
      ),
    );
  }
}

/// Whether the sound is in use, or a button to use it, then its other actions.
class SoundChoice extends StatelessWidget {
  const SoundChoice({
    super.key,
    required this.selected,
    required this.label,
    required this.semanticLabel,
    required this.onChoose,
    this.menu,
  });

  final bool selected;

  /// "Choose", or what says that the sound is in use.
  final String label;
  final String semanticLabel;

  /// Null when the sound cannot be used.
  final VoidCallback? onChoose;
  final Widget? menu;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    return Row(
      spacing: Gaps.sm,
      children: [
        Expanded(
          child: selected
              ? Row(
                  spacing: 6,
                  children: [
                    Icon(Icons.check_circle, size: 20, color: tokens.success),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.text(
                          compact ? TextSize.s14 : TextSize.s15,
                          weight: FontWeight.w700,
                          color: tokens.success,
                        ),
                      ),
                    ),
                  ],
                )
              : _CardButton(
                  builder: OutlinedButton.new,
                  label: label,
                  semanticLabel: semanticLabel,
                  onPressed: onChoose,
                ),
        ),
        ?menu,
      ],
    );
  }
}

/// The price of a sound the player has enough points for.
class UnlockButton extends StatelessWidget {
  const UnlockButton({
    super.key,
    required this.label,
    required this.semanticLabel,
    required this.onPressed,
  });

  final String label;
  final String semanticLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => _CardButton(
    builder: FilledButton.new,
    label: label,
    semanticLabel: semanticLabel,
    onPressed: onPressed,
  );
}

class _CardButton extends StatelessWidget {
  const _CardButton({
    required this.builder,
    required this.label,
    required this.semanticLabel,
    required this.onPressed,
  });

  final Widget Function({
    required VoidCallback? onPressed,
    required Widget child,
    ButtonStyle? style,
  })
  builder;
  final String label;
  final String semanticLabel;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => ButtonScale(
    size: ButtonSize.small,
    child: SizedBox(
      width: double.infinity,
      child: builder(
        onPressed: onPressed,
        style: const ButtonStyle(
          padding: WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: Gaps.sm),
          ),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(label, semanticsLabel: semanticLabel),
        ),
      ),
    ),
  );
}

/// How far the player is from the price of a sound.
class MissingPoints extends StatelessWidget {
  const MissingPoints({super.key, required this.label, required this.progress});

  final String label;

  /// From 0 to 1.
  final double progress;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.bottomLeft,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: context.type.muted(
                  compact ? TextSize.s13 : TextSize.s15,
                  weight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
        SizedBox(height: compact ? 6 : 5),
        ExcludeSemantics(
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 6,
            borderRadius: BorderRadius.circular(3),
            backgroundColor: tokens.raised,
          ),
        ),
        SizedBox(height: compact ? 10 : 8),
      ],
    );
  }
}

/// The place of a sound to add.
///
/// Drawings: `Refonte-sons-*` (tablet and computer).
class AddSoundTile extends StatelessWidget {
  const AddSoundTile({
    super.key,
    required this.label,
    required this.detail,
    required this.onPressed,
  });

  final String label;
  final String detail;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: Material(
          type: MaterialType.transparency,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: tokens.line, width: 2),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: Padding(
              padding: const EdgeInsets.all(Gaps.md),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: Gaps.sm,
                children: [
                  Icon(Icons.add_rounded, size: 30, color: tokens.accent),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: context.type.text(
                      TextSize.s16,
                      weight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    detail,
                    textAlign: TextAlign.center,
                    style: context.type.muted(
                      TextSize.s13,
                      weight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
