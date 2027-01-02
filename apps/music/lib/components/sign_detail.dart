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

import '../layout/device_class.dart';
import '../notation/music_signs.dart';
import '../painters/sign_painter.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import '../theme/play_palette.dart';
import 'kit_picture.dart';

/// Words the drawings of [SignDetail] carry.
typedef SignDetailWords = ({
  String fa,
  String sol,
  String hiHatClosed,
  String hiHatOpen,
});

/// One sign explained: large on its staff, in words, where it is played, and
/// the button that plays it.
///
/// Drawings: `Refonte-lire-*`, `Refonte-batterie-lire-*`,
/// `Refonte-aide-profil-debout-*`.
class SignDetail extends StatelessWidget {
  const SignDetail({
    super.key,
    required this.sign,
    required this.copy,
    required this.words,
    required this.percussion,
    required this.onListen,
    this.loading = false,
  });

  final MusicSign sign;
  final SignCopy copy;
  final SignDetailWords words;
  final bool percussion;
  final VoidCallback onListen;

  /// Whether the sound asked for is still loading.
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    if (context.isUpright) return _upright(context);
    final margin = compact ? 14.0 : 26.0;
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _picture(context, margin),
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              margin,
                              compact ? 8 : (_played ? 15 : 20),
                              margin,
                              compact ? 6 : 14,
                            ),
                            child: _text(context),
                          ),
                        ],
                      ),
                      if (_where(context) case final where?)
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: margin),
                          child: where,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              margin,
              compact ? 10 : 22,
              margin,
              compact ? 12 : 26,
            ),
            child: _listen(context),
          ),
        ],
      ),
    );
  }

  Widget _listen(BuildContext context) {
    final size = context.metrics.compact ? 20.0 : 24.0;
    final upright = context.isUpright;
    return FilledButton.icon(
      key: const Key('sign-listen'),
      onPressed: onListen,
      icon: loading
          ? SizedBox.square(
              dimension: size,
              child: Builder(
                builder: (context) => CircularProgressIndicator(
                  strokeWidth: 2,
                  color: IconTheme.of(context).color,
                ),
              ),
            )
          // The words need the whole button there.
          : upright
          ? null
          : Icon(Icons.volume_up, size: size),
      label: upright
          ? FittedBox(fit: BoxFit.scaleDown, child: Text(copy.listen))
          : Text(copy.listen),
    );
  }

  /// The pictures on one side, the words and the button on the other.
  Widget _upright(BuildContext context) {
    final where = _where(context, height: 126);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 20,
          children: [
            SizedBox(
              width: 216,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: Gaps.lg,
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: _picture(context, 16),
                    ),
                  ),
                  ?where,
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 4, 8, 34),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: SingleChildScrollView(child: _text(context)),
                    ),
                    const SizedBox(height: Gaps.sm),
                    _listen(context),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool get _played => sign.isAccidental || sign.kitPiece != null;

  Widget _picture(BuildContext context, double margin) {
    final tokens = context.tokens.onPaper;
    final compact = context.metrics.compact;
    final upright = context.isUpright;
    final pair = SignPairPainter.draws(sign);
    // Held upright, it takes what the keyboard leaves.
    final height = upright
        ? null
        : context.byFormat(
            phone: _played ? 100.0 : 128.0,
            tablet: _played ? 240.0 : 320.0,
            desktop: _played ? 206.0 : 270.0,
          );
    return ExcludeSemantics(
      child: SizedBox(
        height: height,
        child: ColoredBox(
          color: tokens.paper,
          child: CustomPaint(
            painter: pair
                ? SignPairPainter(
                    sign: sign,
                    space: compact ? 10 : (upright ? 14 : 19),
                    margin: margin,
                    tokens: tokens,
                    captions: (words.hiHatClosed, words.hiHatOpen),
                    captionStyle: context.type.text(
                      compact ? TextSize.s13 : TextSize.s18,
                      weight: FontWeight.w700,
                    ),
                  )
                : SignPainter(
                    sign: sign,
                    space: switch ((compact, _played)) {
                      _ when upright => 14,
                      (true, true) => 10,
                      (true, false) => 13,
                      (false, true) => 21,
                      (false, false) => 26,
                    },
                    tokens: tokens,
                    percussion: percussion,
                    enlarged: true,
                  ),
          ),
        ),
      ),
    );
  }

  Widget _text(BuildContext context) {
    final compact = context.metrics.compact;
    final upright = context.isUpright;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: switch ((compact, _played)) {
        _ when upright => 2,
        (true, true) => 2,
        (true, false) => 7,
        (false, true) => 6,
        (false, false) => 12,
      },
      children: [
        Semantics(
          header: true,
          child: Text(
            copy.name,
            style: context.type.title(
              compact
                  ? TitleSize.s25
                  : upright
                  ? TitleSize.s32
                  : TitleSize.s38,
            ),
          ),
        ),
        Text(
          compact ? copy.shortText ?? copy.text : copy.text,
          style: context.type.text(switch ((compact, _played)) {
            _ when upright => TextSize.s16,
            (true, true) => TextSize.s14,
            (true, false) => TextSize.s15,
            (false, true) => TextSize.s18,
            (false, false) => TextSize.s20,
          }, height: _played ? 1.44 : 1.4),
        ),
      ],
    );
  }

  /// The key or the piece of the kit the sign asks for, or null.
  Widget? _where(BuildContext context, {double? height}) {
    final compact = context.metrics.compact;
    if (sign.isAccidental) {
      final palette = PlayPalette.of(context);
      return ExcludeSemantics(
        child: SizedBox(
          height:
              height ?? context.byFormat(phone: 108, tablet: 210, desktop: 176),
          child: CustomPaint(
            painter: SignKeyboardPainter(
              sign: sign,
              names: (words.fa, words.sol),
              nameStyle: context.type.text(
                compact || height != null ? TextSize.s14 : TextSize.s18,
                weight: FontWeight.w700,
              ),
              compact: compact,
              lit: context.tokens.onPaper.rightHand,
              whiteKey: palette.whiteKey,
              blackKey: palette.blackKey,
            ),
          ),
        ),
      );
    }
    final part = switch (sign) {
      MusicSign.kick => KitPart.kick,
      MusicSign.snare => KitPart.snare,
      MusicSign.hiHat || MusicSign.hiHatOpen => KitPart.hiHat,
      MusicSign.crash => KitPart.crash,
      MusicSign.tomHigh => KitPart.tomHigh,
      MusicSign.tomHiMid => KitPart.tomHiMid,
      MusicSign.tomLow => KitPart.tomLow,
      MusicSign.tomFloor => KitPart.tomFloor,
      _ => null,
    };
    if (part == null) return null;
    return Center(
      child: SizedBox(
        width: compact ? 178 : 340,
        height:
            height ?? context.byFormat(phone: 108, tablet: 250, desktop: 210),
        child: ExcludeSemantics(
          child: KitPicture(
            semanticLabel: copy.name,
            marks: {part: KitMark.lit},
            onCard: true,
          ),
        ),
      ),
    );
  }
}
