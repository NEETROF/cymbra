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

/// A sign of the list: its drawing on paper, its name, and a few words.
///
/// Drawings: `Refonte-lire-*`, `Refonte-batterie-lire-*`.
class SignCard extends StatelessWidget {
  const SignCard({
    super.key,
    required this.sign,
    required this.name,
    required this.hint,
    required this.percussion,
    required this.selected,
    required this.onPressed,
  });

  final MusicSign sign;
  final String name;
  final String hint;
  final bool percussion;
  final bool selected;
  final VoidCallback onPressed;

  /// Height of a card, larger when the player asked for a larger text.
  static double heightOf(BuildContext context) {
    final words = context.metrics.compact ? 34.0 : 58.0;
    return _paper(context) + MediaQuery.textScalerOf(context).scale(words);
  }

  /// Least width that keeps a name on its line.
  static double minWidthOf(BuildContext context) =>
      context.metrics.compact ? 112 : 150;

  static double gapOf(BuildContext context) =>
      context.metrics.compact ? Gaps.sm : 14;

  static double _paper(BuildContext context) => context.isUpright
      ? 88
      : context.byFormat(phone: 58, tablet: 106, desktop: 100);

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(compact ? 12 : 18),
    );
    return Semantics(
      button: true,
      selected: selected,
      label: '$name, $hint',
      excludeSemantics: true,
      onTap: onPressed,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: ShapeDecoration(
          shape: shape.copyWith(
            side: selected
                ? BorderSide(
                    color: tokens.brightness == Brightness.dark
                        ? _ringOnPaperAndDark
                        : tokens.accent,
                    width: 3,
                  )
                : BorderSide.none,
          ),
        ),
        child: Material(
          color: tokens.surface,
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: _paper(context),
                  child: ColoredBox(
                    color: tokens.paper,
                    child: CustomPaint(
                      painter: SignPainter(
                        sign: sign,
                        space: compact ? 7 : 11.5,
                        tokens: tokens.onPaper,
                        percussion: percussion,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 14),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _line(
                          Text(
                            name,
                            style: context.type.text(
                              compact ? TextSize.s13 : TextSize.s17,
                              weight: FontWeight.w600,
                              height: 1.3,
                            ),
                          ),
                        ),
                        if (!compact)
                          _line(
                            Text(
                              hint,
                              style: context.type.muted(
                                TextSize.s14,
                                height: 1.3,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Keeps long names whole: a little smaller rather than cut.
  static Widget _line(Widget text) =>
      FittedBox(fit: BoxFit.scaleDown, child: text);
}

/// The dark theme's accent does not show on paper, and the paper's accent does
/// not show on the page: this one shows on both.
const _ringOnPaperAndDark = Color(0xFF7A4FE0);
