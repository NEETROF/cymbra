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

import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_type.dart';

/// A page that takes the whole window, without the menu: a way out, a title,
/// and what the page is for.
///
/// Drawings: `Refonte-batterie-regler-*`, `Refonte-micro-*`, `Refonte-direct-*`.
class FullPage extends StatelessWidget {
  const FullPage({
    super.key,
    required this.title,
    required this.child,
    this.closes = false,
    this.leaveLabel,
    this.onLeave,
    this.quietTitle = false,
    this.gap,
    this.info,
    this.actions = const [],
    this.footer,
  });

  final String title;
  final Widget child;

  /// A cross instead of an arrow, when leaving gives something up.
  final bool closes;

  /// What the way out says to a screen reader; "back" when null.
  final String? leaveLabel;

  /// Leaves the page when null.
  final VoidCallback? onLeave;

  /// A small title, when the page has a large sentence of its own.
  final bool quietTitle;

  /// Space under the title line, when the content comes closer than usual.
  final double? gap;

  /// Small text beside the title.
  final String? info;

  /// At the end of the title line.
  final List<Widget> actions;

  /// Runs along the bottom edge of the window, such as a keyboard.
  final Widget? footer;

  /// Space on the sides. On a phone it clears the camera cut-out.
  static EdgeInsets sidesOf(BuildContext context) {
    final safe = MediaQuery.paddingOf(context);
    final least = context.metrics.compact ? 24.0 : 40.0;
    return EdgeInsets.only(
      left: math.max(least, safe.left + Gaps.sm),
      right: math.max(least, safe.right + Gaps.sm),
    );
  }

  /// Width of a column beside the main part. A desktop window can be narrower
  /// than its drawing.
  static double sideOf(BuildContext context) => context.metrics.compact
      ? 296
      : math.min(420, MediaQuery.sizeOf(context).width * .38);

  /// What a page about the microphone keeps under its buttons, besides the
  /// margin of every page.
  static double footOf(BuildContext context) =>
      context.byFormat(phone: 0, tablet: Gaps.md, desktop: 0);

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final safe = MediaQuery.paddingOf(context);
    final type = context.type;
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: sidesOf(
              context,
            ).copyWith(top: safe.top + (compact ? 4 : 18)),
            child: SizedBox(
              height: 48,
              child: Row(
                children: [
                  Transform.translate(
                    offset: Offset(compact ? -Gaps.md : -Gaps.sm, 0),
                    child: IconButton(
                      key: const Key('page-back'),
                      tooltip:
                          leaveLabel ??
                          MaterialLocalizations.of(context).backButtonTooltip,
                      onPressed:
                          onLeave ?? () => Navigator.of(context).maybePop(),
                      icon: Icon(closes ? Icons.close : Icons.arrow_back),
                    ),
                  ),
                  Expanded(
                    child: Transform.translate(
                      offset: Offset(compact ? -6 : 7, 0),
                      child: Row(
                        children: [
                          Flexible(
                            child: Semantics(
                              header: true,
                              child: Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: quietTitle
                                    ? type.title(
                                        compact ? TitleSize.s16 : TitleSize.s20,
                                        weight: FontWeight.w700,
                                      )
                                    : type.title(
                                        compact ? TitleSize.s20 : TitleSize.s30,
                                      ),
                              ),
                            ),
                          ),
                          if (info case final info?) ...[
                            SizedBox(width: compact ? Gaps.md : Gaps.xxl),
                            Flexible(
                              child: Text(
                                info,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: type.muted(
                                  compact ? TextSize.s14 : TextSize.s18,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  ...actions,
                ],
              ),
            ),
          ),
          SizedBox(height: gap ?? (compact ? 4 : 22)),
          Expanded(
            child: Padding(
              padding: sidesOf(context).copyWith(
                bottom: footer != null
                    ? (compact ? Gaps.md : Gaps.xxl)
                    : compact
                    ? math.max(14, safe.bottom)
                    : math.max(40, safe.bottom + Gaps.xl),
              ),
              child: child,
            ),
          ),
          ?footer,
        ],
      ),
    );
  }
}
