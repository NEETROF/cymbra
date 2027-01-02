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

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../components/buttons.dart';
import '../components/delay_gauge.dart';
import '../components/device_row.dart';
import '../components/full_page.dart';
import '../components/listening_rings.dart';
import '../components/outcome_page.dart';
import '../components/page_button.dart';
import '../l10n/gen/app_localizations.dart';
import '../state/input_calibration_notifier.dart';
import '../state/player_input_source.dart';
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import '../theme/redesign_theme.dart';
import '../widgets/keep_screen_awake.dart';

/// How the player left the microphone setup when they chose to play.
enum MicrophonePlay { free, waiting }

/// Opens the microphone setup over the whole window (change:
/// add-acoustic-piano-input). Null when the player left without choosing to
/// play; otherwise the caller goes back to the piece and starts it
/// (`Player.playWithMicrophone`).
Future<MicrophonePlay?> openMicrophoneSetup(
  BuildContext context, {
  bool replace = false,
}) {
  final route = MaterialPageRoute<MicrophonePlay>(
    builder: (_) => const MicrophoneSetupScreen(),
  );
  final navigator = Navigator.of(context, rootNavigator: true);
  return replace ? navigator.pushReplacement(route) : navigator.push(route);
}

/// Measures how long the sound takes to come back to the microphone, and says
/// how the player can play with it.
///
/// Drawings: `Refonte-micro-*`.
class MicrophoneSetupScreen extends StatelessWidget {
  const MicrophoneSetupScreen({super.key});

  @override
  Widget build(BuildContext context) => const KeepScreenAwake(
    child: RedesignTheme(child: _SetupLifecycle(child: _Setup())),
  );
}

/// Starts the measure with the page, stops it with the page, and picks it up
/// when the player comes back from the system settings.
class _SetupLifecycle extends ConsumerStatefulWidget {
  const _SetupLifecycle({required this.child});

  final Widget child;

  @override
  ConsumerState<_SetupLifecycle> createState() => _SetupLifecycleState();
}

class _SetupLifecycleState extends ConsumerState<_SetupLifecycle> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.read(inputCalibrationProvider.notifier).resume(),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(ref.read(inputCalibrationProvider.notifier).begin());
      }
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope<MicrophonePlay>(
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) ref.read(inputCalibrationProvider.notifier).cancel();
    },
    child: widget.child,
  );
}

class _Setup extends ConsumerWidget {
  const _Setup();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final (:status, :ms) = ref.watch(
      inputCalibrationProvider.select(
        (s) => (status: s.status, ms: s.measuredMs),
      ),
    );
    final notifier = ref.read(inputCalibrationProvider.notifier);

    void leave(MicrophonePlay? play) => Navigator.of(context).pop(play);
    void playWaiting() => leave(MicrophonePlay.waiting);

    final notHeard = OutcomePage(
      key: const Key('mic-not-heard'),
      title: l10n.micNotHeard,
      text: l10n.micNotHeardText,
      failed: true,
      main: (label: l10n.micRetry, onPressed: notifier.runCalibration),
      other: (label: l10n.micPlayWaiting, onPressed: playWaiting),
      otherWidth: 320,
      child: AdviceCards([
        (
          icon: Icons.headset_off,
          title: l10n.micHeadphones,
          text: l10n.micHeadphonesText,
        ),
        (
          icon: Icons.volume_up,
          title: l10n.micVolume,
          text: l10n.micVolumeText,
        ),
        (icon: Icons.volume_off, title: l10n.micQuiet, text: l10n.micQuietText),
      ]),
    );

    return FullPage(
      title: l10n.micSetupTitle,
      quietTitle: true,
      child: switch (status) {
        CalibrationStatus.idle ||
        CalibrationStatus.done when ms != null => _Result(
          ms: ms,
          onPlayFree: () => leave(MicrophonePlay.free),
          onPlayWaiting: playWaiting,
        ),
        // Before the first measure starts.
        CalibrationStatus.idle || CalibrationStatus.running => _Listening(
          onCancel: () {
            notifier.cancel();
            if (ms == null) Navigator.of(context).maybePop();
          },
        ),
        CalibrationStatus.done || CalibrationStatus.notDetected => notHeard,
        CalibrationStatus.permissionDenied => OutcomePage(
          key: const Key('mic-refused'),
          title: l10n.micRefused,
          text: l10n.micRefusedText,
          failed: true,
          main: (
            label: l10n.micOpenSettingsAction,
            onPressed: notifier.openSystemSettings,
          ),
          other: (
            label: l10n.micPlayWithCable,
            onPressed: () {
              ref
                  .read(storedInputSourceProvider.notifier)
                  .select(PlayerInputSource.midi);
              leave(null);
            },
          ),
          otherWidth: 320,
          child: AdviceCards([
            (
              icon: Icons.settings,
              title: l10n.micOpenSettings,
              text: l10n.micOpenSettingsText,
            ),
            (icon: Icons.mic, title: l10n.micAllow, text: l10n.micAllowText),
            (
              icon: Icons.arrow_back,
              title: l10n.micComeBack,
              text: l10n.micComeBackText,
            ),
          ]),
        ),
        CalibrationStatus.refusedBluetooth => OutcomePage(
          key: const Key('mic-wireless'),
          kind: OutcomeKind.choices,
          title: l10n.micWireless,
          text: l10n.micWirelessText,
          main: (
            label: l10n.micMeasureThis,
            onPressed: notifier.runCalibration,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: context.metrics.compact ? double.infinity : 900,
              ),
              child: Column(
                spacing: context.metrics.compact ? 8 : 14,
                children: [
                  DeviceRow(
                    icon: Icons.mic,
                    name: l10n.micDevice,
                    note: l10n.micAdvised,
                    selected: true,
                  ),
                  DeviceRow(
                    icon: Icons.usb,
                    name: l10n.micUsb,
                    note: l10n.micUsbNone,
                  ),
                  DeviceRow(
                    icon: Icons.headphones,
                    name: l10n.micHeadset,
                    note: l10n.micHeadsetSlow,
                  ),
                ],
              ),
            ),
          ),
        ),
      },
    );
  }
}

class _Listening extends StatelessWidget {
  const _Listening({required this.onCancel});

  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final align = compact ? TextAlign.start : TextAlign.center;
    final title = Semantics(
      header: true,
      liveRegion: true,
      child: Text(
        l10n.micListening,
        textAlign: align,
        style: context.type.title(
          compact ? TitleSize.s30 : TitleSize.s60,
          height: 1.2,
        ),
      ),
    );
    final text = Text(
      l10n.micListeningText,
      textAlign: align,
      style: context.type.muted(
        compact ? TextSize.s17 : TextSize.s20,
        height: 1.4,
      ),
    );
    final cancel = ButtonScale(
      size: compact ? ButtonSize.medium : ButtonSize.large,
      child: SizedBox(
        width: 180,
        child: PageButton(
          key: const Key('mic-cancel'),
          label: l10n.micCancel,
          onPressed: onCancel,
        ),
      ),
    );
    if (compact) {
      return Row(
        key: const Key('mic-listening'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 52),
                Expanded(
                  child: SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: Gaps.sm,
                        children: [title, text],
                      ),
                    ),
                  ),
                ),
                cancel,
                const SizedBox(height: Gaps.xxl),
              ],
            ),
          ),
          const SizedBox(width: Gaps.xl),
          const Center(child: SizedBox(width: 224, child: ListeningRings())),
        ],
      );
    }
    return Column(
      key: const Key('mic-listening'),
      children: [
        const SizedBox(height: 50),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: context.byFormat(
                  phone: 224,
                  tablet: 500,
                  desktop: 420,
                ),
              ),
              child: const ListeningRings(),
            ),
          ),
        ),
        const SizedBox(height: Gaps.sm),
        title,
        SizedBox(height: context.byFormat(phone: 0, tablet: 8, desktop: 2)),
        text,
        SizedBox(height: context.byFormat(phone: 0, tablet: 90, desktop: 114)),
        cancel,
        SizedBox(height: context.byFormat(phone: 0, tablet: 16, desktop: 0)),
      ],
    );
  }
}

class _Result extends ConsumerWidget {
  const _Result({
    required this.ms,
    required this.onPlayFree,
    required this.onPlayWaiting,
  });

  final double ms;
  final VoidCallback onPlayFree;
  final VoidCallback onPlayWaiting;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final free = ms <= kMicFreePlayLimitMs;
    final limit = kMicFreePlayLimitMs.round();
    return OutcomePage(
      key: Key(free ? 'mic-ready' : 'mic-slow'),
      kind: OutcomeKind.gauge,
      title: free ? l10n.micReady : l10n.micSlow,
      text: free ? l10n.micReadyText : l10n.micSlowText,
      main: free
          ? (label: l10n.micStartPlaying, onPressed: onPlayFree)
          : (label: l10n.micPlayWaiting, onPressed: onPlayWaiting),
      other: (
        label: l10n.micMeasureAgain,
        onPressed: ref.read(inputCalibrationProvider.notifier).runCalibration,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: compact ? double.infinity : 1000,
          ),
          child: Card(
            child: Padding(
              padding: context.byFormat(
                phone: const EdgeInsets.fromLTRB(24, 10, 24, 9),
                tablet: const EdgeInsets.fromLTRB(56, 19, 56, 25),
                desktop: const EdgeInsets.fromLTRB(56, 19, 56, 25),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.micDelay,
                          style: context.type.text(
                            compact ? TextSize.s15 : TextSize.s20,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        l10n.micDelayValue(ms.round()),
                        style: context.type.title(
                          compact ? TitleSize.s26 : TitleSize.s44,
                          color: free
                              ? context.tokens.success
                              : context.tokens.leftHand,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(
                    height: context.byFormat(
                      phone: 22,
                      tablet: 72,
                      desktop: 46,
                    ),
                  ),
                  DelayGauge(
                    ms: ms,
                    limitMs: kMicFreePlayLimitMs,
                    withinLabel: compact
                        ? l10n.micZoneBoth
                        : l10n.micZoneBothUpTo(limit),
                    beyondLabel: l10n.micZoneWait,
                    semanticLabel: l10n.micGauge(
                      ms.round(),
                      free ? l10n.micZoneBoth : l10n.micZoneWait,
                    ),
                  ),
                  SizedBox(
                    height: context.byFormat(phone: 9, tablet: 25, desktop: 12),
                  ),
                  Text(
                    free
                        ? l10n.micOnceNote
                        : compact
                        ? l10n.micSlowNoteShort
                        : l10n.micSlowNote,
                    style: context.type.muted(
                      compact ? TextSize.s13 : TextSize.s16,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
