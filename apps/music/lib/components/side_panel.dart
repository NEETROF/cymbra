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

/// Slides a [SidePanel] in from the right, over the veil of the theme of
/// [context]. What is underneath stays where it was.
Future<void> showSidePanel(
  BuildContext context, {
  required String title,
  required WidgetBuilder builder,
}) => showGeneralDialog<void>(
  context: context,
  barrierDismissible: true,
  barrierLabel: title,
  barrierColor: context.tokens.scrim,
  transitionDuration: const Duration(milliseconds: 220),
  pageBuilder: (context, _, _) => builder(context),
  transitionBuilder: (_, animation, _, child) => SlideTransition(
    position: Tween<Offset>(
      begin: const Offset(1, 0),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
    child: child,
  ),
);

/// A sheet on the right edge, as high as the screen: a title, a way out, then
/// [child], which scrolls when it is too long.
///
/// Drawings: `Refonte-classements-joueur-*`.
class SidePanel extends StatelessWidget {
  const SidePanel({
    super.key,
    required this.title,
    required this.child,
    this.closeKey,
  });

  final String title;
  final Widget child;
  final Key? closeKey;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final safe = MediaQuery.paddingOf(context);
    final side = compact ? 20.0 : 32.0;
    return Align(
      alignment: Alignment.centerRight,
      child: Material(
        color: context.tokens.surface,
        borderRadius: BorderRadius.horizontal(
          left: Radius.circular(context.metrics.dialog),
        ),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: (compact ? 368 : 480) + safe.right,
          height: double.infinity,
          child: Padding(
            padding: EdgeInsets.only(right: safe.right, top: safe.top),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    side,
                    compact ? 4 : 20,
                    compact ? 8 : 22,
                    0,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: context.type.title(
                            compact ? TitleSize.s18 : TitleSize.s22,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        key: closeKey,
                        tooltip: MaterialLocalizations.of(
                          context,
                        ).closeButtonTooltip,
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      side,
                      compact ? 6 : 24,
                      side,
                      Gaps.xl + safe.bottom,
                    ),
                    child: child,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
