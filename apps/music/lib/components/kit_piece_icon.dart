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

import '../painters/kit_piece_painter.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';

export '../painters/kit_piece_painter.dart' show KitPieceShape;

/// The small picture of a kit piece in a list. Without a [shape], a question
/// mark: the app does not know which piece it is.
///
/// Drawings: `Refonte-batterie-regler-kit-*`, `Refonte-batterie-direct-*`.
class KitPieceIcon extends StatelessWidget {
  const KitPieceIcon(this.shape, {super.key});

  final KitPieceShape? shape;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final size = compact ? 29.0 : 36.0;
    final shape = this.shape;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: shape == null
            ? CircleAvatar(
                backgroundColor: context.tokens.error,
                child: Text(
                  '?',
                  style: context.type.title(
                    compact ? TitleSize.s16 : TitleSize.s22,
                    color: context.tokens.background,
                  ),
                ),
              )
            : CustomPaint(painter: KitPiecePainter(shape)),
      ),
    );
  }
}
