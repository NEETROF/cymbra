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

import '../components/message_dialog.dart';
import '../l10n/gen/app_localizations.dart';
import '../screens/microphone_setup_screen.dart';
import '../state/app_theme_choice.dart';
import '../state/input_calibration_notifier.dart';
import '../state/player_input_source.dart';
import '../state/player_notifier.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/redesign_theme.dart';
import 'app_snackbar.dart';

/// Isolates the free-run steering side effect (change:
/// add-acoustic-piano-input, spec: Free-Run Gated On Measured Latency): when
/// free play with the microphone was redirected to Wait Mode, say why. A
/// microphone never measured opens a question, with the run on hold; one that
/// is too slow only needs a word.
///
/// Drawings: `Refonte-micro-avant-jeu-libre-*`.
class MicFreeRunListener extends ConsumerWidget {
  const MicFreeRunListener({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Read the stored delay before the first run, which asks for it: otherwise
    // a microphone already measured would look like a new one.
    if (ref.watch(effectivePlayerInputSourceProvider) ==
        PlayerInputSource.microphone) {
      ref.listen(inputCalibrationProvider.select((s) => s.hydrated), (_, _) {});
    }
    ref.listen(playerProvider.select((d) => d.micSteeredToWaitMode), (
      _,
      steered,
    ) {
      if (!steered) return;
      ref.read(playerProvider.notifier).acknowledgeMicSteer();
      if (ref.read(micFreeRunGateProvider) == MicFreeRunGate.latencyTooHigh) {
        showAppToast(
          Overlay.of(context, rootOverlay: true),
          AppLocalizations.of(context).micFreeRunLatencyTooHigh,
        );
      } else {
        // Once the player has finished starting: this puts it on hold.
        Future<void>.microtask(() {
          if (context.mounted) _askToMeasure(context, ref);
        });
      }
    });
    return child;
  }

  Future<void> _askToMeasure(BuildContext context, WidgetRef ref) async {
    final player = ref.read(playerProvider.notifier)..setPlaying(false);
    final tokens = redesignThemeData(
      ref
          .read(appThemeChoiceNotifierProvider)
          .resolve(MediaQuery.platformBrightnessOf(context)),
      context.metrics,
    ).extension<CymbraTokens>()!;
    final measure = await showDialog<bool>(
      context: context,
      barrierColor: tokens.scrim,
      builder: (_) => const RedesignTheme(child: _MeasureFirst()),
    );
    if (measure == null || !context.mounted) return;
    if (!measure) return player.setPlaying(true);

    final play = await openMicrophoneSetup(context);
    if (play == null || !context.mounted) return;
    // The run began as free play: that is what the player gets back.
    if (play == MicrophonePlay.free && ref.read(playerProvider).waitMode) {
      player.toggleWaitMode();
    }
    player.setPlaying(true);
  }
}

class _MeasureFirst extends StatelessWidget {
  const _MeasureFirst();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return MessageDialog(
      title: l10n.micFirstTitle,
      text: l10n.micFirstText,
      actions: [
        OutlinedButton(
          key: const Key('mic-first-wait'),
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.micPlayWaiting),
        ),
        FilledButton(
          key: const Key('mic-first-measure'),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.micSetUp),
        ),
      ],
    );
  }
}
