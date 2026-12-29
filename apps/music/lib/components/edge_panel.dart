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
import '../theme/cymbra_type.dart';

/// A panel on the right edge, as high as the screen, beside what it changes:
/// there is no veil, so the effect of each setting shows at once.
///
/// The [header] and the [footer] stay in place; [child] scrolls between them
/// when the screen is too low.
///
/// Drawings: `Refonte-reglages-*`, `Refonte-choix-*`.
class EdgePanel extends StatelessWidget {
  const EdgePanel({
    super.key,
    required this.semanticLabel,
    required this.header,
    required this.child,
    this.footer,
    this.gap,
  });

  /// Margin on each side of the content.
  static double marginOf(BuildContext context) =>
      context.metrics.compact ? 16 : 28;

  final String semanticLabel;
  final Widget header;
  final Widget child;
  final Widget? footer;

  /// Between the header and the [child].
  final double? gap;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final margin = marginOf(context);
    // A phone lies on its side: the notch takes the place of the margin.
    final safe = MediaQuery.paddingOf(context);
    final right = compact && safe.right > margin ? safe.right : margin;
    final panel = Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: semanticLabel,
      child: Material(
        color: context.tokens.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.horizontal(
            left: Radius.circular(context.metrics.dialog),
          ),
          side: BorderSide(color: context.tokens.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: margin + (compact ? 288 : 376) + right,
          height: double.infinity,
          child: Padding(
            padding: EdgeInsets.only(top: safe.top),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.only(
                    top: compact ? 4 : 14,
                    // The cross stands out of the column of the settings.
                    right: right - (compact ? 16 : 18),
                  ),
                  child: SizedBox(height: 48, child: header),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.only(
                      left: margin,
                      top: gap ?? (compact ? 4 : 14),
                      right: right,
                      bottom: Gaps.sm,
                    ),
                    child: child,
                  ),
                ),
                if (footer case final footer?)
                  Padding(
                    padding: EdgeInsets.only(
                      left: margin,
                      top: Gaps.sm,
                      right: right,
                      bottom: switch ((compact, safe.bottom > 0)) {
                        (true, _) => 8,
                        (false, true) => 36,
                        (false, false) => 28,
                      },
                    ),
                    child: footer,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    // Only the panel comes in from the edge, over the width it takes.
    final opening = ModalRoute.of(context)?.animation;
    return Align(
      alignment: Alignment.centerRight,
      child: opening == null
          ? panel
          : SlideTransition(
              position: opening.drive(
                Tween(
                  begin: const Offset(1, 0),
                  end: Offset.zero,
                ).chain(CurveTween(curve: Curves.easeOutCubic)),
              ),
              child: panel,
            ),
    );
  }
}

/// The header of an [EdgePanel] that has a name rather than tabs: a way back
/// before it, or a cross after it.
class EdgePanelTitle extends StatelessWidget {
  const EdgePanelTitle({super.key, required this.title, this.back, this.close});

  final String title;
  final Widget? back;
  final Widget? close;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return Row(
      children: [
        if (back case final back?) ...[
          SizedBox(width: compact ? 2 : 14),
          back,
          const SizedBox(width: 6),
        ] else
          SizedBox(width: EdgePanel.marginOf(context)),
        Expanded(
          child: Semantics(
            header: true,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                title,
                maxLines: 1,
                style: context.type.title(
                  back == null
                      ? (compact ? TitleSize.s16 : TitleSize.s28)
                      : (compact ? TitleSize.s18 : TitleSize.s26),
                ),
              ),
            ),
          ),
        ),
        ?close,
      ],
    );
  }
}

/// The header of an [EdgePanel] made of several tabs, whose names are its title.
class EdgePanelTabs extends StatelessWidget {
  const EdgePanelTabs({
    super.key,
    required this.controller,
    required this.labels,
    required this.close,
  });

  final TabController controller;
  final List<String> labels;
  final Widget close;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final style = context.type.title(
      compact ? TitleSize.s15 : TitleSize.s25,
      weight: FontWeight.w700,
    );
    return Row(
      children: [
        SizedBox(width: compact ? 5 : 15),
        Expanded(
          child: TabBar(
            controller: controller,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            padding: EdgeInsets.zero,
            labelPadding: EdgeInsets.symmetric(horizontal: compact ? 11 : 13),
            labelStyle: style,
            indicator: UnderlineTabIndicator(
              borderRadius: BorderRadius.circular(2),
              borderSide: BorderSide(
                color: context.tokens.accent,
                width: compact ? 2 : 3,
              ),
              // Close to the names, which are smaller on a phone.
              insets: EdgeInsets.only(bottom: compact ? 8 : 0),
            ),
            unselectedLabelStyle: style,
            tabs: [for (final label in labels) Tab(text: label, height: 48)],
          ),
        ),
        close,
      ],
    );
  }
}

/// The settings of a tab, one under the other.
class EdgePanelBlocks extends StatelessWidget {
  const EdgePanelBlocks(this.children, {super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: context.metrics.compact ? 4 : 24,
    children: children,
  );
}
