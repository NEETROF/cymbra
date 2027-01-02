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

import 'package:flutter/widgets.dart';

import '../theme/cymbra_type.dart';
import 'text_height.dart';

/// [title] ready for two lines: a mark, a number and what they belong to stay on
/// the same one, so that no line ends with `«` or with `n°`.
String unbroken(String title) => title
    .replaceAll('« ', '«\u00a0')
    .replaceAllMapped(RegExp(r' ([»:;!?])'), (match) => '\u00a0${match[1]}')
    .replaceAllMapped(
      RegExp(
        r'\b(n°|nº|No\.|op\.|BWV|KV|K\.|L\.) (?=\d)',
        caseSensitive: false,
      ),
      (match) => '${match[1]}\u00a0',
    );

/// The title of a piece in a card, a row or a panel. A title too long for one
/// line is a little smaller, takes two if it needs them, and ends in dots beyond.
///
/// Drawings: `Refonte-titres-longs-*`, `Refonte-batterie-titres-longs-*`.
class PieceTitle extends StatelessWidget {
  const PieceTitle(
    this.title, {
    super.key,
    required this.size,
    required this.longSize,
    this.weight = FontWeight.w700,
    this.height,
  });

  final String title;

  /// On one line.
  final TitleSize size;

  /// On two lines.
  final TitleSize longSize;
  final FontWeight weight;

  /// The height of the only line, that of the theme without it.
  final double? height;

  /// The style of a title on two lines.
  static TextStyle longStyle(
    BuildContext context,
    TitleSize size, {
    FontWeight weight = FontWeight.w700,
  }) => context.type.title(size, weight: weight).copyWith(height: 1.2);

  /// Whether [title] takes two lines within [width].
  static bool isLong(
    BuildContext context,
    String title,
    TitleSize size,
    double width, {
    FontWeight weight = FontWeight.w700,
    TextScaler? scaler,
  }) =>
      textLineSize(
        context,
        title,
        context.type.title(size, weight: weight),
        scaler: scaler,
      ).width >
      width;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final long = isLong(context, title, size, box.maxWidth, weight: weight);
      return Text(
        long ? unbroken(title) : title,
        maxLines: long ? 2 : 1,
        overflow: TextOverflow.ellipsis,
        style: long
            ? longStyle(context, longSize, weight: weight)
            : context.type.title(size, weight: weight).copyWith(height: height),
      );
    },
  );
}
