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

import '../l10n/gen/app_localizations.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_type.dart';

/// Android-specific advice shown when no MIDI port is enumerated: the two usual
/// causes are a missing USB-OTG adapter and a charge-only cable (which looks
/// identical to a data one). Kept out of the plain "No device detected" row used
/// on other platforms.
class OtgGuidance extends StatelessWidget {
  const OtgGuidance({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final size = context.metrics.compact ? TextSize.s13 : TextSize.s16;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Gaps.xs,
      children: [
        Text(
          l10n.midiOtgTitle,
          style: context.type.text(size, weight: FontWeight.w700),
        ),
        Text(l10n.midiOtgBody, style: context.type.muted(size, height: 1.5)),
      ],
    );
  }
}
