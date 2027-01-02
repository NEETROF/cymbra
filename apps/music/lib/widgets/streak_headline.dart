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

import '../components/big_number.dart';
import '../l10n/gen/app_localizations.dart';
import '../services/streak_service.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_type.dart';

/// The days in a row and the record, on the profile and in the streak window.
class StreakHeadline extends StatelessWidget {
  const StreakHeadline({
    super.key,
    required this.streak,
    this.inDialog = false,
  });

  final StreakView streak;

  /// Drawn larger in the window that is about it.
  final bool inDialog;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    return MergeSemantics(
      child: Row(
        spacing: compact ? 12 : 18,
        children: [
          BigNumber(
            streak.current,
            size: switch ((compact, inDialog)) {
              (true, false) => BigNumberSize.s58,
              (true, true) => BigNumberSize.s70,
              (false, false) => BigNumberSize.s104,
              (false, true) => BigNumberSize.s112,
            },
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.streakDaysTitle(streak.current),
                  style: context.type.title(switch ((compact, inDialog)) {
                    (true, false) => TitleSize.s18,
                    (true, true) => TitleSize.s22,
                    (false, false) => TitleSize.s28,
                    (false, true) => TitleSize.s34,
                  }, weight: inDialog ? FontWeight.w800 : FontWeight.w700),
                ),
                Text(
                  l10n.streakRecord(streak.longest),
                  style: context.type.muted(switch ((compact, inDialog)) {
                    (true, false) => TextSize.s13,
                    (true, true) => TextSize.s14,
                    (false, false) => TextSize.s16,
                    (false, true) => TextSize.s18,
                  }),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
