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

import '../layout/device_class.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'whole_line.dart';

/// A page with its title and, when there is somewhere to go back to, an arrow.
///
/// Drawings: `Refonte-reglages-app-*`, `Refonte-aide-*`, `Refonte-connexions-*`,
/// `Refonte-credits-*`, `Refonte-licences-*`.
class PageFrame extends StatelessWidget {
  const PageFrame({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
    this.contentTop,
  });

  final String title;
  final Widget child;

  /// A short text at the end of the title line.
  final Widget? trailing;

  /// Where the content starts below the top of the page, when its drawing puts
  /// it closer to the title than the others.
  final double? contentTop;

  /// The margin a panel keeps under itself, clear of the system's own bar.
  static double bottomOf(BuildContext context) => math.max(
    MediaQuery.paddingOf(context).bottom,
    context.byFormat(phone: 14, tablet: 32, desktop: 28),
  );

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    // Less above the content where the height is for its parts one under the
    // other.
    final contentTop = this.contentTop ?? (context.isUpright ? 92 : null);
    // Header height and side margins of the drawings, per format.
    final (double header, double left, double right) = context.byFormat(
      phone: (70, 16, 16),
      tablet: (112, 28, 24),
      desktop: (112, 32, 32),
    );
    // Every drawing puts the title there; on a tablet, 78 from the top of the
    // window, 32 of them being the status bar.
    final titleCentre = context.byFormat<double>(
      phone: 36,
      tablet: 46,
      desktop: 54,
    );
    // Not `canPop`: the home stays under the areas of the menu, which are left by
    // the menu. Their route says it.
    final back = ModalRoute.of(context)?.impliesAppBarDismissal ?? false;
    return Scaffold(
      backgroundColor: context.tokens.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              // The arrow stands out of the margin, its sign on the edge.
              padding: EdgeInsets.only(
                left: back ? left - (compact ? 12 : 8) : left,
                right: right,
              ),
              child: SizedBox(
                height: contentTop ?? header,
                child: OverflowBox(
                  // The title keeps its place whatever starts under it.
                  alignment: Alignment.topLeft,
                  minHeight: titleCentre * 2,
                  maxHeight: titleCentre * 2,
                  child: Row(
                    children: [
                      if (back)
                        SizedBox(
                          width: compact ? 52 : 62,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: IconButton(
                              key: const Key('page-back'),
                              icon: const Icon(Icons.arrow_back),
                              tooltip: MaterialLocalizations.of(
                                context,
                              ).backButtonTooltip,
                              onPressed: () => Navigator.maybePop(context),
                            ),
                          ),
                        ),
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: WholeLine(
                            title,
                            style: context.type.title(
                              compact ? TitleSize.s26 : TitleSize.s42,
                            ),
                          ),
                        ),
                      ),
                      ?trailing,
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(left: left, right: right),
                child: child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
