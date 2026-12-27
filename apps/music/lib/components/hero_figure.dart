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

/// The one figure a screen is about, larger than any title.
///
/// Drawings: `Refonte-bilan-*` (the score), `Refonte-niveau-obtenu-*`.
class HeroFigure extends StatelessWidget {
  const HeroFigure({super.key, required this.text, this.size, this.color});

  final String text;

  /// By default that of a score: 132, or 64 on a phone.
  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final size = this.size ?? (context.metrics.compact ? 64.0 : 132.0);
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Text(
        text,
        maxLines: 1,
        style: TextStyle(
          fontFamily: kTitleFamily,
          fontSize: size,
          height: 1.03,
          letterSpacing: size * -.036,
          fontWeight: FontWeight.w800,
          fontVariations: const [
            FontVariation.weight(800),
            FontVariation.opticalSize(96),
          ],
          color: color ?? context.tokens.text,
        ),
      ),
    );
  }
}
