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

import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import 'opening_strip.dart';

/// An [OpeningStrip] on a card, where the view has no room of its own for it: at
/// the very bottom of the screen, or at the top of the falling notes.
///
/// Drawings: `Refonte-batterie-ouverture-portee-*-mobile`,
/// `Refonte-ouverture-partition-*`; at the top, `Refonte-ouverture-*` and
/// `Refonte-ouverture-sans-clavier-*`.
class OpeningBar extends StatelessWidget {
  const OpeningBar({super.key, required this.child, this.atTop = false});

  /// Written for a card (see [OpeningStrip.onCard]).
  final OpeningStrip child;

  /// At the top of the view, over the farthest notes.
  final bool atTop;

  static double _heightOf(BuildContext context, {bool atTop = false}) =>
      OpeningStrip.heightOf(context) +
      switch ((context.metrics.compact, atTop)) {
        (true, false) => 0,
        (true, true) => Gaps.xs,
        (false, _) => Gaps.lg,
      };

  /// From the bottom of the window to the top of the bar, on a large screen.
  static double reachOf(BuildContext context) =>
      _heightOf(context) + _marginOf(context);

  /// From the top of the view to the bottom of a bar [atTop].
  static double topReachOf(BuildContext context) =>
      _topMarginOf(context) + _heightOf(context, atTop: true);

  static double _topMarginOf(BuildContext context) =>
      context.metrics.compact ? 6 : Gaps.md;

  /// On a phone the bar lies in the zone of the home indicator, as the rest of
  /// the player does: the height is scarce.
  static double _marginOf(BuildContext context) => context.metrics.compact
      ? Gaps.xs
      : MediaQuery.viewPaddingOf(context).bottom.clamp(20, 100) + Gaps.xs;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final tokens = context.tokens;
    final height = _heightOf(context, atTop: atTop);
    final two = child.actions.length > 1;
    final width = compact ? (two ? 700.0 : 690.0) : (two ? 900.0 : 860.0);
    final shape = BorderRadius.circular(compact ? 18 : 26);
    return SafeArea(
      top: false,
      bottom: false,
      child: Align(
        alignment: atTop ? Alignment.topCenter : Alignment.bottomCenter,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            Gaps.lg,
            atTop ? _topMarginOf(context) : 0,
            Gaps.lg,
            atTop ? 0 : _marginOf(context),
          ),
          child: SizedBox(
            // Large text widens it, as it raises it.
            width: width * height / (compact ? (atTop ? 52 : 48) : 88),
            height: height,
            child: Material(
              color: tokens.surface,
              elevation: 12,
              shadowColor: tokens.shadow,
              shape: RoundedRectangleBorder(
                borderRadius: shape,
                side: BorderSide(color: tokens.line),
              ),
              child: Padding(
                padding: compact
                    ? const EdgeInsets.only(left: 16, right: 8)
                    : const EdgeInsets.only(left: 28, right: 18),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
