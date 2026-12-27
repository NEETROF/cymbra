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

import '../components/level_bar.dart';
import '../l10n/gen/app_localizations.dart';
import '../services/curator_rewards_service.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_type.dart';

/// The level, what is left before the next one, and the way done.
class LevelProgress extends StatelessWidget {
  const LevelProgress({
    super.key,
    required this.rewards,
    required this.titleSize,
  });

  final CuratorRewardsView rewards;
  final TitleSize titleSize;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final left = rewards.nextLevelAt - rewards.lifetimePoints;
    final atMax = rewards.nextLevelAt <= rewards.levelFloor;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: compact ? 6 : 14,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          spacing: Gaps.sm,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                l10n.curatorLevel(rewards.level),
                style: context.type.title(titleSize),
              ),
            ),
            Flexible(
              child: Text(
                atMax ? l10n.curatorAtMaxLevel : l10n.levelPointsLeft(left),
                textAlign: TextAlign.end,
                style: context.type.muted(
                  compact ? TextSize.s13 : TextSize.s15,
                ),
              ),
            ),
          ],
        ),
        LevelBar(value: rewards.levelProgress),
      ],
    );
  }
}
