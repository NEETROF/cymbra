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
import 'text_height.dart';

/// Good news in a window: a picture on a soft accent, over the words, or beside
/// them on a phone.
///
/// Drawings: `Refonte-badge-obtenu-*`, `Refonte-niveau-obtenu-*`.
class AnnouncementDialog extends StatelessWidget {
  const AnnouncementDialog({
    super.key,
    required this.picture,
    required this.lead,
    required this.title,
    required this.text,
    required this.actions,
  });

  final Widget picture;

  /// A few words over the title.
  final String lead;
  final String title;
  final String text;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final tokens = context.tokens;
    final type = context.type;
    final words = Padding(
      padding: compact
          ? const EdgeInsets.fromLTRB(24, 26, 24, 22)
          : const EdgeInsets.fromLTRB(36, 26, 36, 34),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    lead,
                    style: type.text(
                      compact ? TextSize.s15 : TextSize.s18,
                      weight: FontWeight.w700,
                      color: tokens.accent,
                    ),
                  ),
                  if (!compact) const SizedBox(height: 4),
                  Text(
                    title,
                    style: type.title(compact ? TitleSize.s34 : TitleSize.s46),
                  ),
                  SizedBox(height: compact ? 4 : 6),
                  Text(
                    text,
                    style: type.muted(
                      compact ? TextSize.s15 : TextSize.s18,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          ButtonScale(
            size: ButtonSize.large,
            child: TextButtonTheme(
              data: TextButtonThemeData(
                style: TextButton.styleFrom(
                  foregroundColor: tokens.text,
                ).merge(TextButtonTheme.of(context).style),
              ),
              child: OverflowBar(
                alignment: MainAxisAlignment.end,
                overflowAlignment: OverflowBarAlignment.end,
                spacing: 12,
                overflowSpacing: 8,
                children: actions,
              ),
            ),
          ),
        ],
      ),
    );
    final ground = ColoredBox(
      color: tokens.accentSoft,
      child: Center(child: picture),
    );
    return Dialog(
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: compact
            ? BoxConstraints(
                maxWidth: 610,
                maxHeight: heightForText(context, 288),
              )
            : BoxConstraints(
                maxWidth: 580,
                maxHeight: heightForText(context, 560),
              ),
        child: compact
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(width: 230, child: ground),
                  Expanded(child: words),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Flexible(
                    flex: 27,
                    child: SizedBox(height: 270, child: ground),
                  ),
                  Expanded(flex: 29, child: words),
                ],
              ),
      ),
    );
  }
}
