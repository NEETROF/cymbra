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

/// The style of the largest title size, up to [wanted], at which every text
/// holds in [room] without cutting a word.
TextStyle fittedTitle(
  BuildContext context, {
  required Iterable<String> texts,
  required TitleSize wanted,
  required Size room,
  FontWeight weight = FontWeight.w700,
  double height = 1.2,
}) {
  final scaler = MediaQuery.textScalerOf(context);
  TextStyle styleOf(TitleSize size) =>
      context.type.title(size, weight: weight).copyWith(height: height);
  for (final size in TitleSize.values.reversed) {
    if (size.size > wanted.size) continue;
    final style = styleOf(size);
    final fits = texts.every((text) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: Directionality.of(context),
        textScaler: scaler,
      )..layout(maxWidth: room.width.clamp(1, double.infinity));
      final fits =
          painter.height <= room.height &&
          painter.minIntrinsicWidth <= room.width + .5;
      painter.dispose();
      return fits;
    });
    if (fits) return style;
  }
  return styleOf(TitleSize.values.first);
}

/// The narrowest width, up to [width], that keeps [text] on as many lines: the
/// last one is never a lonely word.
double balancedWidth(BuildContext context, InlineSpan text, double width) {
  final painter = TextPainter(
    text: text,
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout(maxWidth: width);
  final height = painter.height;
  var least = painter.width / 2;
  var most = painter.width;
  // One line has nothing to balance.
  if (painter.computeLineMetrics().length > 1) {
    while (most - least > 4) {
      final middle = (least + most) / 2;
      painter.layout(maxWidth: middle);
      if (painter.height > height) {
        least = middle;
      } else {
        most = middle;
      }
    }
  }
  painter.dispose();
  return most.ceilToDouble();
}

/// One idea, as large as its room allows, under quiet staff lines.
///
/// Drawings: `Refonte-lecon-texte-*`.
class PaperStatement extends StatelessWidget {
  const PaperStatement({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return LayoutBuilder(
      builder: (context, constraints) {
        final room = Size(
          (constraints.maxWidth - 60).clamp(1, compact ? 620 : 1000),
          constraints.maxHeight,
        );
        final style = fittedTitle(
          context,
          texts: [text],
          wanted: compact ? TitleSize.s27 : TitleSize.s50,
          room: room,
          height: 1.34,
        );
        return Align(
          // The lines above weigh on it: a little over the middle.
          alignment: const Alignment(0, -.5),
          child: SizedBox(
            width: balancedWidth(
              context,
              TextSpan(text: text, style: style),
              room.width,
            ),
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: style.copyWith(color: context.tokens.text),
            ),
          ),
        );
      },
    );
  }
}
