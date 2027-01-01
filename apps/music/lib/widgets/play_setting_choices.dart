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

import '../components/choice_card.dart';
import '../components/kit_piece_row.dart';
import '../l10n/gen/app_localizations.dart';
import '../screens/drum_calibration_screen.dart';
import '../screens/microphone_setup_screen.dart';
import '../screens/midi_monitor_screen.dart';
import '../services/platform_info.dart';
import '../services/soundfont_catalog_service.dart'
    show serverSoundFontsProvider;
import '../state/audio_routing.dart';
import '../state/drum_input_mapping_notifier.dart';
import '../state/piano_catalog.dart';
import '../state/player_notifier.dart';
import '../state/player_preferences.dart';
import '../state/reward_shop_notifier.dart';
import '../state/selected_kit.dart';
import '../state/selected_piano.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_type.dart';
import 'kit_piece_labels.dart';
import 'otg_guidance.dart';

/// Delay offered for a wireless output: the middle of the 100 to 300 ms that
/// Bluetooth usually adds. Only ever offered: the real one is not measurable.
const int kSuggestedWirelessOffsetMs = 200;

class _Cards extends StatelessWidget {
  const _Cards(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: context.metrics.compact ? 6 : 10,
    children: children,
  );
}

TextStyle _noteStyle(BuildContext context) => context.type.muted(
  context.metrics.compact ? TextSize.s13 : TextSize.s16,
  height: context.metrics.compact ? 1.4 : 1.5,
);

/// The sounds of the instrument the piece is written for.
class SoundChoices extends ConsumerStatefulWidget {
  const SoundChoices({super.key});

  @override
  ConsumerState<SoundChoices> createState() => _SoundChoicesState();
}

class _SoundChoicesState extends ConsumerState<SoundChoices> {
  @override
  void initState() {
    super.initState();
    // So that a sound added to the catalogue appears without a restart.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.invalidate(serverSoundFontsProvider);
      // Prices that could not be read are asked for again.
      if (ref.read(rewardShopProvider).hasError) {
        ref.invalidate(rewardShopProvider);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final percussion = ref.watch(playerProvider.select((d) => d.isPercussion));
    final family = percussion ? SoundFamily.percussion : SoundFamily.keyboard;
    final selected = percussion
        ? ref.watch(selectedKitProvider)
        : ref.watch(selectedPianoProvider);
    final shop = ref.watch(rewardShopItemsByKeyProvider);
    final hidden = ref.watch(hiddenSoundIdsProvider);
    final sounds = [
      for (final sound in ref.watch(pianoCatalogProvider))
        if (sound.family == family && !hidden.contains(sound.id)) sound,
    ];
    if (sounds.isEmpty) {
      return Text(l10n.kitPickerEmpty, style: _noteStyle(context));
    }
    return _Cards([
      for (final sound in sounds)
        if (shop[sound.id] case final item?
            when item.pointCost > 0 && !item.owned)
          ChoiceCard(
            key: Key('sound-${sound.id}'),
            icon: Icons.lock_outline,
            title: sound.label,
            detail: l10n.soundLocked,
            selected: false,
            onTap: null,
          )
        else
          ChoiceCard(
            key: Key('sound-${sound.id}'),
            icon: Icons.graphic_eq,
            title: sound.label,
            // Some licences ask for the name of the author to be shown.
            detail: sound.license == null
                ? null
                : [sound.license, ?sound.attribution].join(' · '),
            selected: sound.id == selected,
            onTap: () => percussion
                ? ref.read(selectedKitProvider.notifier).select(sound.id)
                : ref.read(selectedPianoProvider.notifier).select(sound.id),
          ),
    ]);
  }
}

/// The keyboards or the drum kits plugged in, and the way out when none works.
class InstrumentChoices extends ConsumerWidget {
  const InstrumentChoices({super.key, required this.onPlay});

  /// The microphone was set up from the live notes, and the player plays.
  final ValueChanged<MicrophonePlay> onPlay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final (percussion, ports) = ref.watch(
      playerProvider.select((d) => (d.isPercussion, d.midiPorts)),
    );
    final chosen = ref.watch(
      playerPreferencesProvider.select((p) => p.midiPort),
    );
    final player = ref.read(playerProvider.notifier);
    void choose(String? port) {
      // Opening again a port already open can lose the device on Android.
      if (port != chosen) player.selectMidiPort(port);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Cards([
          ChoiceCard(
            key: const Key('instrument-auto'),
            icon: Icons.stars_rounded,
            title: l10n.inputAutoTitle,
            detail: percussion ? l10n.inputAutoDrums : l10n.inputAutoPiano,
            selected: !ports.contains(chosen),
            onTap: () => choose(null),
          ),
          for (final port in ports)
            ChoiceCard(
              key: Key('instrument-$port'),
              icon: Icons.usb,
              title: port,
              detail: l10n.midiConnected,
              selected: port == chosen,
              onTap: () => choose(port),
            ),
        ]),
        SizedBox(height: context.metrics.compact ? Gaps.md : Gaps.xl),
        if (ports.isEmpty && ref.watch(isAndroidProvider))
          const OtgGuidance()
        else
          Text(
            percussion ? l10n.inputMissingDrums : l10n.inputMissingPiano,
            style: _noteStyle(context),
          ),
        const SizedBox(height: Gaps.sm),
        // For the drums, the live notes are one level down, in the calibration:
        // there, the guided pass is the answer to a silent pad.
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: percussion
              ? PanelLink(
                  key: const Key('open-drum-calibration'),
                  label: l10n.calibrationOpen,
                  onPressed: () => openDrumCalibration(context, forPiece: true),
                )
              : PanelLink(
                  key: const Key('open-midi-monitor'),
                  label: l10n.midiMonitorOpen,
                  onPressed: () => openMidiMonitor(context, onPlay: onPlay),
                ),
        ),
        if (percussion) const _CalibrationCoverage(),
      ],
    );
  }
}

/// What the connected kit still has to learn for this piece, and what it was
/// said not to have: the piece does not wait for that.
class _CalibrationCoverage extends ConsumerWidget {
  const _CalibrationCoverage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (connected, targets) = ref.watch(
      playerProvider.select((d) => (d.midiConnected, d.calibrationTargets)),
    );
    if (!connected || targets.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final mapping = ref.watch(activeDrumMappingProvider);
    final missing = [
      for (final id in targets)
        if (!mapping.byPiece.containsKey(id) && !mapping.absent.contains(id))
          kitPieceLabelOf(l10n, id),
    ];
    final absent = [
      for (final id in targets)
        if (mapping.absent.contains(id)) kitPieceLabelOf(l10n, id),
    ];
    final style = _noteStyle(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (missing.isNotEmpty)
          Text(
            key: const Key('calibration-missing'),
            l10n.calibrationScoreMissing(missing.join(' · ')),
            style: style,
          )
        else if (absent.isEmpty)
          Text(
            key: const Key('calibration-complete'),
            l10n.calibrationScoreComplete,
            style: style,
          ),
        if (absent.isNotEmpty)
          Text(
            key: const Key('calibration-absent'),
            l10n.calibrationScoreAbsent(absent.join(' · ')),
            style: style,
          ),
      ],
    );
  }
}

/// Where the sound goes out. A phone or a tablet decides it itself: the page
/// then says what is in use and opens the choice of the device.
class OutputChoices extends ConsumerWidget {
  const OutputChoices({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final routing = ref.watch(audioRoutingProvider);
    final offset = ref.watch(playerProvider.select((d) => d.outputOffsetMs));
    final outputs = ref.read(audioRoutingProvider.notifier);
    final active = routing.active;
    final wanted = ref.watch(
      playerPreferencesProvider.select((p) => p.audioOutput),
    );
    final chosen = routing.outputs.any((o) => o.name == wanted) ? wanted : null;

    ChoiceCard card(
      AudioRoute route, {
      required bool selected,
      required VoidCallback onTap,
    }) => ChoiceCard(
      key: Key('output-${route.name}'),
      icon: _icon(route.kind),
      // On Android the USB path is unreliable below the app: the label says so.
      title: routing.usbExperimental && route.kind == AudioRouteKind.usb
          ? l10n.soundOutputExperimentalDevice(route.name)
          : route.name,
      detail: route.kind.isWireless ? l10n.outputDelayed : l10n.outputNoDelay,
      selected: selected,
      onTap: onTap,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: context.metrics.compact ? Gaps.md : Gaps.xl,
      children: [
        _Cards([
          if (routing.canSelectDevice) ...[
            ChoiceCard(
              key: const Key('output-system'),
              icon: Icons.devices,
              title: l10n.soundOutputSystemDefault,
              detail: l10n.outputSystemHint,
              selected: chosen == null,
              onTap: () => outputs.selectOutput(null),
            ),
            for (final route in routing.outputs)
              card(
                route,
                selected: route.name == chosen,
                onTap: () => outputs.selectOutput(route.name),
              ),
          ] else if (active != null)
            card(active, selected: true, onTap: outputs.presentRoutePicker)
          else
            Text(l10n.soundOutputUnknownRoute, style: _noteStyle(context)),
        ]),
        if (!routing.canSelectDevice)
          ElevatedButton(
            key: const Key('sound-output-route-picker'),
            onPressed: outputs.presentRoutePicker,
            child: Text(l10n.soundOutputChangeRoute),
          )
        // What is really in use, when it is not what was asked for.
        else if (active != null && chosen != null && active.name != chosen)
          Text(
            l10n.soundOutputActuallyUsing(active.name),
            style: _noteStyle(context),
          ),
        // Offered only while nothing was set: a delay the player chose stays.
        if (routing.isWireless && offset == 0)
          AdviceCard(
            key: const Key('sound-output-offset-suggestion'),
            text: l10n.outputWirelessAdvice,
            action: l10n.outputSetDelay(kSuggestedWirelessOffsetMs),
            onAction: () => ref
                .read(playerProvider.notifier)
                .setOutputOffsetMs(kSuggestedWirelessOffsetMs),
          ),
      ],
    );
  }

  static IconData _icon(AudioRouteKind kind) => switch (kind) {
    AudioRouteKind.bluetooth ||
    AudioRouteKind.headphones => Icons.headphones_rounded,
    AudioRouteKind.usb => Icons.usb,
    _ => Icons.volume_up_rounded,
  };
}
