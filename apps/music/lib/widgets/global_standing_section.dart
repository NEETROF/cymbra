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
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../components/ranking.dart';
import '../screens/community_screen.dart';
import '../state/global_leaderboard_notifier.dart';
import '../state/instrument_context.dart';
import '../state/leaderboard.dart';
import '../theme/redesign_theme.dart';
import 'leaderboard_text.dart';

/// The signed-in player's place in the season on their own profile (change:
/// add-global-leaderboard), for the instrument in use, and the way to the
/// rankings.
///
/// The server always returns a caller their OWN rank among the public entries, so
/// a **private or under-age** player sees their place here exactly like anyone
/// else: they are simply not listed to others. A failed read must not break the
/// profile, so the card then says only where it leads.
class GlobalStandingSection extends ConsumerWidget {
  const GlobalStandingSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = LeaderboardText.of(context);
    final board = ref.watch(
      globalLeaderboardProvider(
        LeaderboardMode.tempo,
        '',
        ref.watch(effectiveInstrumentContextProvider),
      ),
    );
    return RedesignTheme(
      child: StandingCard(
        key: const Key('global-standing-open'),
        title: board.maybeWhen(
          data: (board) => switch (board.own) {
            null => text.l10n.leaderboardNoPlace,
            final own => text.placeOf(own.rank, board.total),
          },
          orElse: () => text.l10n.communityTitle,
        ),
        subtitle: text.l10n.globalStandingTitle,
        hint: text.l10n.globalStandingOpen,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const CommunityScreen()),
        ),
      ),
    );
  }
}
