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
/// Drawings: `Refonte-lire-*`, `Refonte-batterie-lire-*`.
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
            child: FilledButton.icon(
              key: const Key('sign-listen'),
              onPressed: onListen,
              icon: loading
                  ? SizedBox.square(
                      dimension: compact ? 20 : 24,
                      child: Builder(
                        builder: (context) => CircularProgressIndicator(
                          strokeWidth: 2,
                          color: IconTheme.of(context).color,
                        ),
                      ),
                    )
                  : Icon(Icons.volume_up, size: compact ? 20 : 24),
              label: Text(copy.listen),
            ),
          ),
        ],
      ),
    );
  }

  bool get _played => sign.isAccidental || sign.kitPiece != null;

  Widget _picture(BuildContext context, double margin) {
    final tokens = context.tokens.onPaper;
    final compact = context.metrics.compact;
    final pair = SignPairPainter.draws(sign);
    final height = context.byFormat(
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
                    space: compact ? 10 : 19,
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: switch ((compact, _played)) {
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
            style: context.type.title(compact ? TitleSize.s25 : TitleSize.s38),
          ),
        ),
        Text(
          compact ? copy.shortText ?? copy.text : copy.text,
          style: context.type.text(switch ((compact, _played)) {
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
  Widget? _where(BuildContext context) {
    final compact = context.metrics.compact;
    if (sign.isAccidental) {
      final palette = PlayPalette.of(context);
      return ExcludeSemantics(
        child: SizedBox(
          height: context.byFormat(phone: 108, tablet: 210, desktop: 176),
          child: CustomPaint(
            painter: SignKeyboardPainter(
              sign: sign,
              names: (words.fa, words.sol),
              nameStyle: context.type.text(
                compact ? TextSize.s14 : TextSize.s18,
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
        height: context.byFormat(phone: 108, tablet: 250, desktop: 210),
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
