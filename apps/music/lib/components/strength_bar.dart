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

import '../theme/cymbra_tokens.dart';

/// How hard a note was played, as a small bar.
///
/// Drawings: `Refonte-direct-*`, `Refonte-batterie-direct-*`.
class StrengthBar extends StatelessWidget {
  const StrengthBar({
    super.key,
    required this.velocity,
    required this.color,
    this.track,
    this.height = 6,
    this.semanticLabel,
  });

  /// From 0 to 127, as the instrument sends it.
  final int velocity;
  final Color color;
  final Color? track;
  final double height;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => Semantics(
    label: semanticLabel,
    excludeSemantics: true,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: LinearProgressIndicator(
        value: (velocity / 127).clamp(0, 1),
        minHeight: height,
        color: color,
        backgroundColor: track ?? context.tokens.raised,
      ),
    ),
  );
}
