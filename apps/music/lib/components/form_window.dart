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

import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'buttons.dart';

/// A window to fill in or to read: its title, blocks one under the other, and
/// its actions at the bottom right, the main one last.
///
/// On a phone, [side] stands in a second column. The actions stay in view
/// when a keyboard takes the height. The blocks are in `window_blocks.dart`.
///
/// Drawings: `Refonte-son-*`, `Refonte-sons-proposes-*`,
/// `Refonte-proposer-*`, and every window made by `formB` of
/// `design/music/generator/new.mjs`.
class FormWindow extends StatelessWidget {
  const FormWindow({
    super.key,
    required this.title,
    required this.width,
    required this.phoneWidth,
    required this.actions,
    this.text,
    this.children = const [],
    this.side = const [],
    this.closable = true,
  });

  final String title;
  final String? text;
  final double width;
  final double phoneWidth;
  final List<Widget> children;
  final List<Widget> side;
  final List<Widget> actions;

  /// Whether it has a cross; a question that must be answered has none.
  final bool closable;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final margin = compact ? 22.0 : 34.0;
    final gap = compact ? 12.0 : 20.0;
    final twoColumns = compact && side.isNotEmpty;
    final blocks = [...children, if (!twoColumns) ...side];
    Widget column(List<Widget> blocks) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: gap,
      children: blocks,
    );
    return Dialog(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: compact ? phoneWidth : width),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _TitleLine(title: title, margin: margin, closable: closable),
            Flexible(
              child: _Scrolled(
                margin: margin,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (text case final text?)
                      Padding(
                        padding: EdgeInsets.only(bottom: compact ? 12 : 22),
                        child: Text(
                          text,
                          style: context.type.muted(
                            compact ? TextSize.s14 : TextSize.s18,
                            height: compact ? 20 / 14 : 26 / 18,
                          ),
                        ),
                      )
                    else
                      SizedBox(height: compact ? 10 : 8),
                    if (twoColumns)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 26,
                        children: [
                          Expanded(child: column(children)),
                          Expanded(child: column(side)),
                        ],
                      )
                    else
                      column(blocks),
                  ],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                margin,
                blocks.isEmpty ? 0 : gap,
                margin,
                compact ? 18 : 30,
              ),
              child: ButtonScale(
                size: ButtonSize.large,
                side: compact ? 24 : 34,
                child: OverflowBar(
                  alignment: MainAxisAlignment.end,
                  overflowAlignment: OverflowBarAlignment.end,
                  spacing: Gaps.md,
                  overflowSpacing: Gaps.sm,
                  children: actions,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What is between the title and the buttons. It scrolls when it is too tall,
/// with a bar that stays: a list cut between two lines looks complete.
class _Scrolled extends StatefulWidget {
  const _Scrolled({required this.margin, required this.child});

  final double margin;
  final Widget child;

  @override
  State<_Scrolled> createState() => _ScrolledState();
}

class _ScrolledState extends State<_Scrolled> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RawScrollbar(
    controller: _controller,
    thumbVisibility: true,
    thickness: 4,
    radius: const Radius.circular(2),
    thumbColor: context.tokens.mutedText,
    crossAxisMargin: context.metrics.compact ? 9 : 16,
    child: ScrollConfiguration(
      // A computer draws its own bar as well.
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: SingleChildScrollView(
        controller: _controller,
        padding: EdgeInsets.symmetric(horizontal: widget.margin),
        child: widget.child,
      ),
    ),
  );
}

class _TitleLine extends StatelessWidget {
  const _TitleLine({
    required this.title,
    required this.margin,
    required this.closable,
  });

  final String title;
  final double margin;
  final bool closable;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return Padding(
      padding: EdgeInsets.only(
        left: margin,
        right: closable ? (compact ? 8 : 20) : margin,
        top: closable ? (compact ? 12 : 30) : (compact ? 18 : 31),
        bottom: closable ? (compact ? 0 : 10) : (compact ? 5 : 8),
      ),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: context.type.title(
                  compact ? TitleSize.s22 : TitleSize.s32,
                ),
              ),
            ),
          ),
          if (closable)
            IconButton(
              icon: Icon(Icons.close, color: context.tokens.mutedText),
              tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
              onPressed: () => Navigator.of(context).maybePop(),
            ),
        ],
      ),
    );
  }
}
