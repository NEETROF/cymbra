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

import '../painters/kit_picture_painter.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';

export '../painters/kit_picture_painter.dart' show KitMark, KitPart;

/// The drum kit of the drawings, each piece in the state given by [marks].
///
/// Drawings: `Refonte-batterie-lire-*`, `Refonte-batterie-regler-*`.
class KitPicture extends StatelessWidget {
  const KitPicture({
    super.key,
    required this.semanticLabel,
    this.marks = const {},
    this.checked = const {},
    this.labels = const {},
    this.onCard = false,
  });

  /// What the picture shows, for a screen reader.
  final String semanticLabel;

  /// A piece left out is drawn plain.
  final Map<KitPart, KitMark> marks;

  /// The pieces that carry a tick.
  final Set<KitPart> checked;

  /// The names written on the pieces; none when empty.
  final Map<KitPart, String> labels;

  /// Whether it sits on a card instead of the page.
  final bool onCard;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Semantics(
      label: semanticLabel,
      image: true,
      child: CustomPaint(
        size: Size.infinite,
        painter: KitPicturePainter(
          marks: marks,
          checked: checked,
          labels: labels,
          labelStyle: context.type.text(TextSize.s15, weight: FontWeight.w600),
          tokens: tokens,
          backdrop: onCard ? tokens.surface : tokens.background,
          compact: context.metrics.compact,
        ),
      ),
    );
  }
}
