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

import '../components/measure_bar.dart';
import '../l10n/gen/app_localizations.dart';
import '../screens/measure_select_screen.dart';
import '../state/measure_notes.dart';
import '../state/player_notifier.dart';
import '../theme/cymbra_metrics.dart';
import 'coach_target.dart';

/// The measures of the piece under the bar of the player. Sliding along them
/// opens the choice of the passage on them.
///
/// Drawings: `Refonte-lecteur-*`, `Refonte-visite-pass-*`.
class PlayerMeasures extends ConsumerWidget {
  const PlayerMeasures({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notes = ref.watch(playerProvider.select(notesPerMeasure));
    if (notes.isEmpty) return const SizedBox.shrink();
    final (percussion, current, fraction, range) = ref.watch(
      playerProvider.select((d) {
        final here = d.armed ? null : d.measureAt(d.referenceMs);
        return (
          d.isPercussion,
          // Before the first note, the first measure is the one to come.
          here == null ? 0 : d.writtenMeasureAt(here.index),
          // Fine enough to look smooth, coarse enough not to rebuild at every
          // frame. Only the numbered measures fill as they are played.
          here == null || !d.isPercussion
              ? 0.0
              : (here.fraction * 100).round() / 100,
          d.isSelectiveRun
              ? (d.practiceStartMeasure!, d.practiceEndMeasure!)
              : null,
        );
      }),
    );
    final done = ref.watch(
      playerProvider.select(
        (d) => d.songEndMs <= 0
            ? 0
            : (100 * d.referenceMs / d.songEndMs).clamp(0, 100).round(),
      ),
    );
    return Padding(
      key: const Key('player-measures'),
      padding: EdgeInsets.symmetric(
        horizontal: context.metrics.compact ? 0 : 16,
      ),
      child: CoachTarget(
        anchor: CoachAnchor.passage,
        child: MeasureBar(
          notes: notes,
          numbered: percussion,
          current: current,
          fraction: fraction,
          range: range,
          label: AppLocalizations.of(context).playbackProgressLabel(done),
          onRange: (first, last) =>
              openMeasureSelect(context, ref, draft: (first, last)),
        ),
      ),
    );
  }
}
