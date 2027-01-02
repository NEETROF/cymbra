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

import '../components/player_controls.dart';
import '../l10n/gen/app_localizations.dart';
import '../state/player_data.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';

/// Which hands the player plays, in the colours of their notes. Touching a hand
/// turns it on or off; one hand always stays.
///
/// Drawings: `Refonte-lecteur-*`.
class HandChips extends StatelessWidget {
  const HandChips({
    super.key,
    required this.selected,
    required this.onSelected,
    this.others = true,
  });

  final Hand selected;

  /// Null when the hands cannot be changed now: the chips then only name the
  /// colours.
  final ValueChanged<Hand>? onSelected;

  /// Whether a hand that is not played is there too.
  final bool others;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = context.tokens;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: Gaps.sm,
      children: [
        for (final (other, label, color) in [
          (Hand.right, l10n.handLeft, tokens.leftHand),
          (Hand.left, l10n.handRight, tokens.rightHand),
        ])
          if (others || selected != other)
            ColorToggle(
              color: color,
              label: label,
              value: selected != other,
              onTap: switch (onSelected) {
                null => null,
                final select => () {
                  if (selected == Hand.both) {
                    select(other);
                  } else if (selected == other) {
                    select(Hand.both);
                  }
                },
              },
            ),
      ],
    );
  }
}
