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
import 'piece_title.dart';
import 'text_height.dart';

/// [text] with a capital first, as at the start of a line.
String capitalized(String text) =>
    text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);

/// The piece an open page is about, in its bar: the title, and one line under
/// it. A title too long for one line is a little smaller and takes two, where the
/// bar is high enough.
///
/// Larger text grows as far as the bar is high. The title may end in dots, but
/// never inside a number: "No. 1…" is not No. 10. Under it, [about] leaves first,
/// then [detail] is written as small as drawn, then [shortDetail] stands for it.
///
/// Drawings: `Refonte-lecteur-*`, `Refonte-etat-lecteur-*`, `Refonte-revoir-*`,
/// `Refonte-titres-longs-lecteur-*`, `Refonte-batterie-titres-longs-lecteur-*`.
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
    final oneLine = context.type.title(
      compact ? TitleSize.s16 : TitleSize.s20,
      weight: FontWeight.w700,
    );
    final line = [about, detail].where((s) => s.isNotEmpty).join(' · ');
    // Without what came before it, the detail begins the line.
    final alone = about.isEmpty || detail.isEmpty ? line : capitalized(detail);
    Widget lines(
      Widget? under, {
      required TextStyle style,
      required bool long,
      String? cut,
    }) => Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            cut ?? (long ? unbroken(title) : title),
            semanticsLabel: long || cut != null ? title : null,
            maxLines: long ? 2 : 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
        ?under,
      ],
    );
    return LayoutBuilder(
      builder: (context, box) {
        // Two lines are those of a phone in a bar too low for the larger ones.
        final low = compact || box.maxHeight < 2 * 20 + 18;
        final twoLines = context.type
            .title(
              low ? TitleSize.s14 : TitleSize.s17,
              weight: FontWeight.w700,
              height: low ? 16 / 14 : 20 / 17,
            )
            .copyWith(letterSpacing: oneLine.letterSpacing);
        TextStyle detailIn({required bool long}) => context.type.muted(
          (long ? low : compact) ? TextSize.s12 : TextSize.s14,
          weight: FontWeight.w500,
          height: !long ? 1.4 : (low ? 15 / 12 : 18 / 14),
        );
        Size drawn(String text, TextStyle style) =>
            textLineSize(context, text, style, scaler: TextScaler.noScaling);
        double heightOf({required bool long}) =>
            (long
                ? 2 * drawn(title, twoLines).height
                : drawn(title, oneLine).height) +
            drawn(line, detailIn(long: long)).height;
        final long =
            textLineSize(context, title, oneLine).width > box.maxWidth &&
            heightOf(long: true) <= box.maxHeight;
        final height = heightOf(long: long);
        final detailStyle = detailIn(long: long);
        Widget whole(String text) => Text(
          text,
          semanticsLabel: text == shortDetail ? alone : null,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: detailStyle,
        );
        return MediaQuery.withClampedTextScaling(
          // Lines are laid out in whole pixels: one is kept for each.
          maxScaleFactor: math.max(1, (box.maxHeight - 2) / height),
          child: Builder(
            builder: (context) {
              bool fits(String text) =>
                  textLineSize(context, text, detailStyle).width <=
                  box.maxWidth;
              // Words may end in dots at the drawn size, but not a number.
              final cuttable = shortDetail.isEmpty && !isTextEnlarged(context);
              Widget? shrunk() {
                for (final text in [alone, shortDetail]) {
                  if (text.isEmpty) continue;
                  if (drawn(text, detailStyle).width > box.maxWidth) continue;
                  return fits(text)
                      ? whole(text)
                      : FittedBox(fit: BoxFit.scaleDown, child: whole(text));
                }
                return cuttable ? whole(alone) : null;
              }

              final under = fits(line) ? whole(line) : shrunk();
              return lines(
                long: long,
                style: long ? twoLines : oneLine,
                cut: long
                    ? _cut(
                        unbroken(title),
                        (text) => holdsIn(
                          context,
                          text,
                          twoLines,
                          box.maxWidth,
                          maxLines: 2,
                        ),
                      )
                    : _cut(
                        title,
                        (text) =>
                            textLineSize(context, text, oneLine).width <=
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
