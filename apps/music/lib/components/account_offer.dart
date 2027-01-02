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
import '../painters/rising_notes_painter.dart';
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'buttons.dart';
import 'cards.dart';
import 'text_height.dart';

/// What an account opens, beside the pieces included in the app: a few notes
/// going up, a large number, what it counts, and the two ways in. With little
/// room the words stay whole: the notes get smaller, then give way.
///
/// Drawings: `Refonte-catalogue-sans-compte-*`,
/// `Refonte-batterie-catalogue-sans-compte-*`,
/// `Refonte-catalogue-sans-compte-petit-*`.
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
        // Narrower than drawn beside the pieces, smaller words hold on as many
        // lines.
        final narrow = !compact && constraints.maxWidth < 400;
        final side = compact ? 18.0 : (narrow ? 24.0 : 32.0);
        final width = constraints.maxWidth - 2 * side;
        final numberSize = compact
            ? 52.0
            : (104 - math.max(0, 336 - width) * .8).clamp(48.0, 104.0);
        final numberHeight = compact
            ? 64.0
            : (upright ? 96.0 : 136 * numberSize / 104);
        final titleStyle = context.type.title(
          compact ? TitleSize.s17 : TitleSize.s28,
        );
        final title = compact
            ? titleStyle.copyWith(height: 1.25)
            : titleStyle.copyWith(
                height: 1.25,
                fontSize: (width / 12).clamp(18.0, 28.0),
              );
        final text = context.type.muted(compact ? TextSize.s14 : TextSize.s18);
        final gap = upright || narrow
            ? 12.0
            : context.byFormat(phone: 8.0, tablet: 26.0, desktop: 18.0);
        final words =
            (number == null ? 0 : numberHeight) +
            textHeightIn(context, this.title, title, width) +
            gap +
            textHeightIn(context, this.text, text, width);
        final drawn = context.byFormat(
          phone: number == null ? 72.0 : 92.0,
          tablet: 240.0,
          desktop: 200.0,
        );
        return Padding(
          padding: EdgeInsets.fromLTRB(
            side,
            compact ? 8 : (narrow ? 14 : 28),
            side,
            compact ? 14 : 20,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, room) {
                    final free = math.min(drawn, room.maxHeight - words);
                    // Under a list, the words need its room.
                    final pictured = !upright && free >= (compact ? 40 : 90);
                    // A smaller number, rather than words cut short.
                    final tight = math.max(0, words - room.maxHeight);
                    return SingleChildScrollView(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: pictured ? 0 : room.maxHeight,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisAlignment: upright
                              ? MainAxisAlignment.start
                              : MainAxisAlignment.center,
                          children: [
                            if (pictured)
                              SizedBox(
                                height: free,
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
                              // On one line, whatever the language adds around
                              // it.
                              SizedBox(
                                height: math.max(numberHeight - tight, 40),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    number,
                                    style: context.type
                                        .title(
                                          TitleSize.s56,
                                          color: tokens.accent,
                                        )
                                        .copyWith(
                                          fontSize: numberSize,
                                          letterSpacing: numberSize / -26,
                                          height: 1.1,
                                        ),
                                  ),
                                ),
                              ),
                            Text(this.title, style: title),
                            SizedBox(height: gap),
                            Text(this.text, style: text),
                          ],
                        ),
                      ),
                    );
                  },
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
