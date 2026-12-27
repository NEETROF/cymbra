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

/// The square of something to agree to, ticked or not. It only shows the
/// state: the line it stands on is what one touches.
///
/// Drawings: `Refonte-import-verifier-*`, `Refonte-proposer-son-*`.
class TickSquare extends StatelessWidget {
  const TickSquare({
    super.key,
    required this.checked,
    required this.size,
    required this.radius,
    required this.tickSize,
  });

  final bool checked;

  /// The drawings give the windows a slightly larger square than the pages.
  final double size;
  final double radius;
  final double tickSize;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: checked ? tokens.accent : null,
        border: checked ? null : Border.all(color: tokens.mutedText, width: 2),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: checked
          ? Icon(Icons.check, size: tickSize, color: tokens.onAccent)
          : null,
    );
  }
}
