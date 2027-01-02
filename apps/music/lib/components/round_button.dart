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

/// An icon alone in a circle on the soft accent, or on the full one while what
/// it opens is on screen.
///
/// Drawings: `Refonte-catalogue-mobile` ("Mes partitions", "Ajouter"),
/// `Refonte-profil-mobile` (who sees the profile).
class RoundButton extends StatelessWidget {
  const RoundButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.on,
    this.size,
    this.quiet = false,
  });

  final IconData icon;

  /// Read aloud, and shown when the pointer rests on it.
  final String label;
  final VoidCallback onPressed;

  /// `null` for a button that stays the same.
  final bool? on;

  /// The room it takes, all of it for the finger. By default, the circle has a
  /// little more room around it than it shows.
  final double? size;

  /// The colours of the pills it stands beside, instead of the accent.
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final active = on ?? false;
    final circle = size ?? CymbraMetrics.touch;
    return Semantics(
      toggled: on,
      child: IconButton(
        onPressed: onPressed,
        tooltip: label,
        iconSize: quiet ? 20 : circle / 2,
        style: IconButton.styleFrom(
          fixedSize: Size.square(circle),
          tapTargetSize: size == null ? null : MaterialTapTargetSize.shrinkWrap,
          backgroundColor: active
              ? tokens.accent
              : (quiet ? tokens.surface : tokens.accentSoft),
          foregroundColor: active
              ? tokens.onAccent
              : (quiet ? tokens.text : tokens.accent),
        ),
        icon: Icon(icon),
      ),
    );
  }
}
