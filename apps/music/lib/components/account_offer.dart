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
import '../painters/rising_notes_painter.dart';
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'buttons.dart';
import 'cards.dart';

/// What an account opens, beside the pieces included in the app: a few notes
/// going up, a large number, what it counts, and the two ways in.
///
/// Drawings: `Refonte-catalogue-sans-compte-*`,
/// `Refonte-batterie-catalogue-sans-compte-*`.
class AccountOffer extends StatelessWidget {
  const AccountOffer({
    super.key,
    required this.drums,
    required this.title,
    required this.text,
    required this.main,
    required this.quiet,
    this.number,
  });

  final bool drums;

  /// Left out when it would not impress.
  final String? number;
  final String title;
  final String text;
  final Widget main;
  final Widget quiet;

  @override
  Widget build(BuildContext context) => PaperSurface(
    child: LayoutBuilder(
      builder: (context, constraints) {
        final compact = context.metrics.compact;
        final upright = context.isUpright;
        final tokens = context.tokens;
        return Padding(
          padding: compact
              ? const EdgeInsets.fromLTRB(18, 8, 18, 14)
              : const EdgeInsets.fromLTRB(32, 28, 32, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Under a list, the words need its room.
                      if (!upright)
                        SizedBox(
                          height: context.byFormat(
                            phone: number == null ? 72 : 92,
                            tablet: 240,
                            desktop: 200,
                          ),
                          child: ExcludeSemantics(
                            child: CustomPaint(
                              painter: RisingNotesPainter(
                                drums: drums,
                                line: CymbraTokens.staffLine,
                                ink: tokens.text,
                                notes: tokens.rightHand,
                              ),
                            ),
                          ),
                        ),
                      if (number case final number?)
                        // On one line, whatever the language adds around it.
                        SizedBox(
                          height: compact ? 64 : (upright ? 96 : 136),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              number,
                              style: context.type
                                  .title(TitleSize.s56, color: tokens.accent)
                                  .copyWith(
                                    fontSize: compact ? 52 : 104,
                                    letterSpacing: compact ? -2 : -4,
                                    height: 1.1,
                                  ),
                            ),
                          ),
                        ),
                      Text(
                        title,
                        style: context.type
                            .title(compact ? TitleSize.s17 : TitleSize.s28)
                            .copyWith(height: 1.25),
                      ),
                      SizedBox(
                        height: upright
                            ? 12
                            : context.byFormat(
                                phone: 8,
                                tablet: 26,
                                desktop: 18,
                              ),
                      ),
                      Text(
                        text,
                        style: context.type.muted(
                          compact ? TextSize.s14 : TextSize.s18,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: compact ? 6 : 16),
              ButtonScale(size: ButtonSize.large, child: main),
              SizedBox(height: compact ? 6 : 10),
              ButtonScale(size: ButtonSize.medium, child: quiet),
            ],
          ),
        );
      },
    ),
  );
}
