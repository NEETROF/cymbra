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

import 'package:flutter/widgets.dart';

/// The drawn height [drawn] of something that holds text, made higher in the
/// same proportion when the player asked for larger text. Never lower.
double heightForText(BuildContext context, double drawn) {
  const reference = 16.0;
  final scale = MediaQuery.textScalerOf(context).scale(reference) / reference;
  return drawn * math.max(1, scale);
}

/// Whether the player asked for text larger than the drawings have.
bool isTextEnlarged(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(16) > 16;

/// The height [text] takes in [style] within [width], on as many lines as it
/// needs, at the size the player asked for.
double textHeightIn(
  BuildContext context,
  String text,
  TextStyle style,
  double width,
) => spanHeightIn(context, TextSpan(text: text, style: style), width);

/// Same as [textHeightIn], for a text of several styles.
double spanHeightIn(BuildContext context, InlineSpan text, double width) {
  final painter = TextPainter(
    text: TextSpan(style: DefaultTextStyle.of(context).style, children: [text]),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout(maxWidth: math.max(0, width));
  final height = painter.height;
  painter.dispose();
  return height;
}

/// Whether [text] holds on [maxLines] lines of [width] in [style], at the size
/// the player asked for.
bool holdsIn(
  BuildContext context,
  String text,
  TextStyle style,
  double width, {
  required int maxLines,
}) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: DefaultTextStyle.of(context).style.merge(style),
    ),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: maxLines,
  )..layout(maxWidth: math.max(0, width));
  final holds = !painter.didExceedMaxLines;
  painter.dispose();
  return holds;
}

/// The room [text] takes on one line in [style], at the size the player asked
/// for or with [scaler].
Size textLineSize(
  BuildContext context,
  String text,
  TextStyle? style, {
  TextScaler? scaler,
}) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: DefaultTextStyle.of(context).style.merge(style),
    ),
    textDirection: Directionality.of(context),
    textScaler: scaler ?? MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final size = painter.size;
  painter.dispose();
  // Rounded up: the text is laid out in whole pixels.
  return Size(size.width.ceilToDouble() + 1, size.height);
}
