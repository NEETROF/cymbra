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

import '../components/tour_step.dart';
import '../l10n/gen/app_localizations.dart';
import '../state/coaching_notifier.dart';
import '../state/player_data.dart';
import '../state/player_notifier.dart';
import '../theme/cymbra_metrics.dart';
import 'coach_copy.dart';
import 'coach_target.dart';

/// The guided tour over the player, before the piece can start: nothing under
/// it is played or judged. When it ends the piece stands ready.
class PlayerTour extends ConsumerStatefulWidget {
  const PlayerTour({super.key});

  @override
  ConsumerState<PlayerTour> createState() => _PlayerTourState();
}

class _PlayerTourState extends ConsumerState<PlayerTour> {
  /// The control of the current step, in the coordinates of this widget. Null
  /// until it is laid out, or when it is not on the screen.
  Rect? _target;
  PlayerCoachStep? _step;
  PlayerCoachStep? _followed;

  /// The view to give back after the sign, which only a score shows.
  RenderMode? _viewBefore;

  void _follow(PlayerCoachStep? step) {
    final player = ref.read(playerProvider.notifier);
    if (step == PlayerCoachStep.sign) {
      final mode = ref.read(playerProvider).mode;
      if (mode == RenderMode.synthesia || mode == RenderMode.stage) {
        _viewBefore = mode;
        player.showMode(RenderMode.staff);
      }
    } else if (step == null) {
      if (_viewBefore case final view?) player.showMode(view);
      _viewBefore = null;
      player.arm();
    }
  }

  /// Rects exist only after layout, and the score is drawn a frame later.
  void _resolve(PlayerCoachStep step, {int retries = 6}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || ref.read(coachingProvider).step != step) return;
      final registry = ref.read(coachTargetRegistryProvider);
      final rect = switch (step.anchor) {
        final anchor? => registry.rectFor(anchor),
        null => registry.signRect?.call(),
      };
      final box = context.findRenderObject();
      if (rect == null || box is! RenderBox) {
        if (retries > 0) {
          _resolve(step, retries: retries - 1);
          WidgetsBinding.instance.scheduleFrame();
        }
        return;
      }
      final here = rect.shift(-box.localToGlobal(Offset.zero));
      if (here != _target) setState(() => _target = here);
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(coachingProvider.select((s) => s.step), (_, _) {
      // The tour starts while another change of the same state is being told, so
      // the value told here may be older than the state.
      final step = ref.read(coachingProvider).step;
      if (step == _followed) return;
      _followed = step;
      _follow(step);
    });
    final step = ref.watch(coachingProvider.select((s) => s.step));
    if (step != _step) {
      _step = step;
      _target = null;
    }
    if (step == null) return const SizedBox.shrink();
    // The window may have changed size: the control is looked for each time.
    MediaQuery.sizeOf(context);
    _resolve(step);

    final l10n = AppLocalizations.of(context);
    final coaching = ref.read(coachingProvider.notifier);
    final copy = playerCoachCopy(
      l10n,
      step,
      percussion: ref.watch(playerProvider.select((d) => d.isPercussion)),
      compact: context.metrics.compact,
    );
    final last = step.next == null;
    // Going back leaves the tour, not the piece.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) coaching.skipTour();
      },
      child: TourStep(
        key: Key('tour-${step.name}'),
        target: _target,
        title: copy.title,
        text: copy.body,
        progress: l10n.coachStepOf(
          step.index + 1,
          PlayerCoachStep.values.length,
        ),
        next: last ? l10n.coachDone : l10n.coachNext,
        onNext: coaching.nextStep,
        skip: last ? null : l10n.coachSkip,
        onSkip: coaching.skipTour,
      ),
    );
  }
}
