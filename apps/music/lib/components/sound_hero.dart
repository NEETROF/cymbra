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

import '../painters/kit_stage_painter.dart';
import '../painters/sound_picture_painter.dart';
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'buttons.dart';
import 'sound_card.dart' show soundTextScale;

/// Whether the screen is as high as the tablet of the drawings.
bool _isTall(BuildContext context) => MediaQuery.sizeOf(context).height > 960;

/// The sound in use, and an instrument to try it with.
///
/// Drawings: `Refonte-sons-*`, `Refonte-batterie-sons-*`, top.
class SoundHero extends StatelessWidget {
  const SoundHero({
    super.key,
    required this.caption,
    required this.name,
    required this.detail,
    required this.listenLabel,
    required this.playing,
    required this.onListen,
    required this.hint,
    required this.stage,
  });

  final String caption;
  final String name;

  /// Left out on a phone.
  final String? detail;
  final String listenLabel;
  final bool playing;
  final VoidCallback onListen;

  /// Says that the instrument can be touched.
  final String hint;

  /// A [KeyboardStage] or a [KitStage].
  final Widget stage;

  static double _drawnHeight(BuildContext context) =>
      context.metrics.compact ? 122 : (_isTall(context) ? 266 : 216);

  /// Its height at the size of text of [context].
  static double heightOf(BuildContext context) =>
      _drawnHeight(context) +
      (soundTextScale(context) - 1) * (context.metrics.compact ? 56 : 100);

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final tall = _isTall(context);
    final height = _drawnHeight(context);
    return Material(
      color: tokens.surface,
      borderRadius: BorderRadius.circular(compact ? 16 : 24),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: heightOf(context),
        child: LayoutBuilder(
          builder: (context, constraints) => Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: math.min(compact ? 206 : 368, constraints.maxWidth * .4),
                child: _words(context, compact: compact, tall: tall),
              ),
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(child: stage),
                    Positioned(
                      left: Gaps.sm,
                      right: Gaps.sm,
                      top: compact ? 16 - 9 : height * .12 - 11,
                      child: IgnorePointer(
                        child: Text(
                          hint,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: context.type.text(
                            compact ? TextSize.s13 : TextSize.s16,
                            weight: FontWeight.w600,
                            color: KitStagePainter.hintColor,
                          ),
                        ),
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

  Widget _words(
    BuildContext context, {
    required bool compact,
    required bool tall,
  }) => Padding(
    padding: EdgeInsets.only(
      left: compact ? 16 : 32,
      right: compact ? Gaps.sm : Gaps.lg,
      top: compact ? 17 : (tall ? 53 : 39),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          caption,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.type.muted(
            compact ? TextSize.s13 : TextSize.s16,
            weight: FontWeight.w500,
          ),
        ),
        SizedBox(height: compact ? 0 : (tall ? 5 : 1)),
        Semantics(
          header: true,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              name,
              maxLines: 1,
              style: compact
                  ? context.type.title(TitleSize.s24)
                  : context.type.title(TitleSize.s42).copyWith(height: 1.2),
            ),
          ),
        ),
        if (!compact)
          Padding(
            padding: EdgeInsets.only(top: tall ? 7 : 1),
            child: Text(
              detail ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.muted(TextSize.s14, weight: FontWeight.w500),
            ),
          ),
        SizedBox(height: compact ? 1 : (tall ? 24 : 14)),
        Transform.translate(
          offset: const Offset(-4, 0),
          child: _ListenAction(
            label: listenLabel,
            playing: playing,
            onPressed: onListen,
          ),
        ),
      ],
    ),
  );
}

class _ListenAction extends StatelessWidget {
  const _ListenAction({
    required this.label,
    required this.playing,
    required this.onPressed,
  });

  final String label;
  final bool playing;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return ButtonScale(
      size: ButtonSize.small,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        style: ButtonStyle(
          padding: WidgetStatePropertyAll(
            EdgeInsets.only(left: compact ? 19 : 21, right: compact ? 18 : 20),
          ),
          iconSize: const WidgetStatePropertyAll(22),
          textStyle: WidgetStatePropertyAll(
            context.type.text(
              compact ? TextSize.s14 : TextSize.s16,
              weight: FontWeight.w600,
            ),
          ),
        ),
        icon: Icon(playing ? Icons.stop_rounded : Icons.play_arrow_rounded),
        label: Text(label),
      ),
    );
  }
}

/// Follows the fingers over an instrument: tells which key each one enters and
/// leaves, several at a time.
class _Touches extends StatefulWidget {
  const _Touches({
    required this.keyAt,
    required this.onPress,
    required this.onRelease,
    required this.child,
  });

  final int? Function(Offset position) keyAt;
  final ValueChanged<int> onPress;
  final ValueChanged<int> onRelease;
  final Widget child;

  @override
  State<_Touches> createState() => _TouchesState();
}

class _TouchesState extends State<_Touches> {
  final _keys = <int, int>{};

  void _moveTo(int pointer, int? key) {
    final from = _keys[pointer];
    if (from == key) return;
    if (from != null) {
      _keys.remove(pointer);
      if (!_keys.containsValue(from)) widget.onRelease(from);
    }
    if (key != null) {
      if (!_keys.containsValue(key)) widget.onPress(key);
      _keys[pointer] = key;
    }
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.opaque,
    onPointerDown: (e) => _moveTo(e.pointer, widget.keyAt(e.localPosition)),
    onPointerMove: (e) => _moveTo(e.pointer, widget.keyAt(e.localPosition)),
    onPointerUp: (e) => _moveTo(e.pointer, null),
    onPointerCancel: (e) => _moveTo(e.pointer, null),
    child: widget.child,
  );
}

/// A keyboard to touch: one octave on a phone, two elsewhere, middle C on it.
class KeyboardStage extends StatelessWidget {
  const KeyboardStage({
    super.key,
    required this.model,
    required this.label,
    required this.sounding,
    required this.onPress,
    required this.onRelease,
  });

  final SoundModel model;

  /// For a screen reader.
  final String label;

  /// Keys that sound, by MIDI number.
  final Set<int> sounding;
  final ValueChanged<int> onPress;
  final ValueChanged<int> onRelease;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final first = compact ? 60 : 48;
    final painter = KeyboardPicturePainter(
      KeyboardRecipe.of(model),
      octaves: compact ? 1 : 2,
      keysTop: compact ? .26 : .24,
      playable: true,
      pressed: {for (final key in sounding) key - first},
      pressedColor: KeyboardPicturePainter.pressedOn(context.tokens.brightness),
    );
    return Semantics(
      label: label,
      child: LayoutBuilder(
        builder: (context, constraints) => _Touches(
          keyAt: (position) {
            final step = painter
                .playRow(constraints.biggest)
                .semitoneAt(position);
            return step == null ? null : first + step;
          },
          onPress: onPress,
          onRelease: onRelease,
          child: CustomPaint(painter: painter, child: const SizedBox.expand()),
        ),
      ),
    );
  }
}

/// Four pieces of a drum kit to touch.
class KitStage extends StatelessWidget {
  const KitStage({
    super.key,
    required this.names,
    required this.hitLabel,
    required this.sounding,
    required this.onPress,
    required this.onRelease,
  });

  final Map<StagePiece, String> names;

  /// What a screen reader says of a piece.
  final String Function(String name) hitLabel;

  /// Pieces that sound, by MIDI number.
  final Set<int> sounding;
  final ValueChanged<int> onPress;
  final ValueChanged<int> onRelease;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final tall = _isTall(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final layout = KitStageLayout(
          size: constraints.biggest,
          scale: compact ? .52 : (tall ? 1.12 : .92),
          hit: compact ? -1 : (tall ? 22 : 10),
        );
        return _Touches(
          keyAt: (position) => layout.pieceAt(position)?.gm,
          onPress: onPress,
          onRelease: onRelease,
          child: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: KitStagePainter(
                    layout: layout,
                    names: names,
                    nameStyle: context.type.text(
                      compact ? TextSize.s12 : TextSize.s16,
                      weight: FontWeight.w600,
                    ),
                    sounding: {
                      for (final piece in StagePiece.values)
                        if (sounding.contains(piece.gm)) piece,
                    },
                  ),
                ),
              ),
              for (final piece in StagePiece.values)
                Positioned.fromRect(
                  rect: layout.touchOf(piece),
                  child: Semantics(
                    button: true,
                    label: hitLabel(names[piece]!),
                    onTap: () {
                      onPress(piece.gm);
                      onRelease(piece.gm);
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
