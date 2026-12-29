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

import '../components/countdown_figure.dart';
import '../state/countdown.dart';
import '../state/player_data.dart';
import '../state/player_notifier.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/play_palette.dart';

/// The countdown before a piece started with the play button in free run, over
/// the player while the playhead is still: 3, 2, 1. Each figure grows and fades
/// in as the one before fades out.
class CountdownOverlay extends ConsumerWidget {
  const CountdownOverlay({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final label = ref.watch(
      playerProvider.select((d) => countdownLabel(d.countdownMs)),
    );
    if (label == null) return const SizedBox.shrink();
    final falling = ref.watch(
      playerProvider.select(
        (d) => d.mode == RenderMode.synthesia || d.mode == RenderMode.stage,
      ),
    );
    final drums = ref.watch(playerProvider.select((d) => d.isPercussion));
    // In the middle of what is read, above the keys or the drums.
    final raised = drums
        ? context.byFormat<double>(phone: 30, tablet: 76, desktop: 70)
        : context.byFormat<double>(phone: 20, tablet: 36, desktop: 30);
    return IgnorePointer(
      child: Transform.translate(
        offset: Offset(0, -raised),
        child: Center(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: ScaleTransition(
                scale: Tween<double>(begin: .4, end: 1).animate(
                  CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
                ),
                child: child,
              ),
            ),
            child: CountdownFigure(
              key: ValueKey(label),
              label: label,
              behind: falling ? PlayPalette.of(context).background : null,
            ),
          ),
        ),
      ),
    );
  }
}
