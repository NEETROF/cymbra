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
import 'text_height.dart';

/// [text] with a capital first, as at the start of a line.
String capitalized(String text) =>
    text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);

/// The piece an open page is about, in its bar: the title, and one line under
/// it.
///
/// Larger text grows as far as the bar is high. The title may end in dots, but
/// never inside a number: "No. 1…" is not No. 10. Under it, [about] leaves first,
/// then [detail] is written as small as drawn, then [shortDetail] stands for it.
///
/// Drawings: `Refonte-lecteur-*`, `Refonte-etat-lecteur-*`, `Refonte-revoir-*`.
class PieceHeading extends StatelessWidget {
  const PieceHeading({
    super.key,
    required this.title,
    this.about = '',
    required this.detail,
    this.shortDetail = '',
  });

  final String title;

  /// What comes before [detail] when there is room for both.
  final String about;
  final String detail;

  /// What stands for [detail] when there is no room for it. A screen reader
  /// still says [detail].
  final String shortDetail;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final titleStyle = context.type.title(
      compact ? TitleSize.s16 : TitleSize.s20,
      weight: FontWeight.w700,
    );
    final detailStyle = context.type.muted(
      compact ? TextSize.s12 : TextSize.s14,
      weight: FontWeight.w500,
    );
    final line = [about, detail].where((s) => s.isNotEmpty).join(' · ');
    // Without what came before it, the detail begins the line.
    final alone = about.isEmpty || detail.isEmpty ? line : capitalized(detail);
    Widget lines(Widget? under, {String? cut}) => Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            cut ?? title,
            semanticsLabel: cut == null ? null : title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: titleStyle,
          ),
        ),
        ?under,
      ],
    );
    Widget whole(String text) => Text(
      text,
      semanticsLabel: text == shortDetail ? alone : null,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: detailStyle,
    );
    return LayoutBuilder(
      builder: (context, box) {
        Size drawn(String text, TextStyle style) =>
            textLineSize(context, text, style, scaler: TextScaler.noScaling);
        final height =
            drawn(title, titleStyle).height + drawn(line, detailStyle).height;
        return MediaQuery.withClampedTextScaling(
          // Lines are laid out in whole pixels: one is kept for each.
          maxScaleFactor: math.max(1, (box.maxHeight - 2) / height),
          child: Builder(
            builder: (context) {
              bool fits(String text) =>
                  textLineSize(context, text, detailStyle).width <=
                  box.maxWidth;
              Widget? under;
              if (fits(line)) {
                under = whole(line);
              } else {
                for (final text in [alone, shortDetail]) {
                  if (text.isEmpty) continue;
                  if (drawn(text, detailStyle).width > box.maxWidth) continue;
                  under = fits(text)
                      ? whole(text)
                      : FittedBox(fit: BoxFit.scaleDown, child: whole(text));
                  break;
                }
              }
              // Words may end in dots at the drawn size, but not a number.
              if (shortDetail.isEmpty && !isTextEnlarged(context)) {
                under ??= whole(alone);
              }
              return lines(
                cut: _cut(
                  title,
                  (text) =>
                      textLineSize(context, text, titleStyle).width <=
                      box.maxWidth,
                ),
                under,
              );
            },
          ),
        );
      },
    );
  }

  /// The start of [title] that [fits], with dots, or null when all of it does.
  static String? _cut(String title, bool Function(String text) fits) {
    if (fits(title)) return null;
    final digit = RegExp(r'\d');
    var kept = title.characters;
    while (kept.length > 1) {
      final next = title.characters.elementAt(kept.length - 1);
      kept = kept.skipLast(1);
      if (digit.hasMatch(next) && digit.hasMatch(kept.last)) continue;
      final text = '${kept.string.trimRight()}…';
      if (fits(text)) return text;
    }
    return '…';
  }
}
