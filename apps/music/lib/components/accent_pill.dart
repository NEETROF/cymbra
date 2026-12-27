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

/// Something just won, on a soft accent: "+5 points".
///
/// Drawings: `Refonte-bilan-*`.
class AccentPill extends StatelessWidget {
  const AccentPill({super.key, required this.label, required this.icon});

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    return Container(
      height: compact ? 32 : 40,
      padding: EdgeInsets.symmetric(horizontal: compact ? 16 : 20),
      decoration: ShapeDecoration(
        color: tokens.accentSoft,
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          Icon(icon, size: compact ? 18 : 21, color: tokens.accent),
          Text(
            label,
            style: context.type.text(
              compact ? TextSize.s14 : TextSize.s16,
              weight: FontWeight.w700,
              color: tokens.accent,
            ),
          ),
        ],
      ),
    );
  }
}
