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

import '../components/edge_panel.dart';
import '../components/facts_card.dart';
import '../components/kit_piece_row.dart';
import '../components/setting_controls.dart';
import '../l10n/gen/app_localizations.dart';
import '../screens/input_choice_screen.dart';
import '../screens/measure_select_screen.dart';
import '../screens/microphone_setup_screen.dart';
import '../screens/play_settings_panel.dart';
import '../state/acoustic_input_access.dart';
import '../state/audio_routing.dart';
import '../state/drum_input_mapping_notifier.dart';
import '../state/drum_kit.dart';
import '../state/lesson_context.dart';
import '../state/notation_notifier.dart';
import '../state/piano_catalog.dart';
import '../state/selected_kit.dart';
import '../state/selected_piano.dart';
import '../state/player_data.dart';
import '../state/player_input_source.dart';
import '../state/player_notifier.dart';
import '../state/player_preferences.dart';
import '../state/practice_places.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_type.dart';
import 'kit_parts.dart';
import 'kit_piece_labels.dart';
import 'run_part_name.dart';
import 'setting_option_row.dart';

/// The largest delay the slider offers: past it, the number no longer describes
/// any real device.
const int kMaxOutputOffsetMs = 500;

/// Opens another page of the panel.
typedef OpenSettingsPage = void Function(PlaySettingsPage page);

/// What is played, and how.
class PlayTab extends ConsumerWidget {
  const PlayTab({super.key, required this.onPassage});

  /// Leaves the settings to choose the measures to practise.
  final VoidCallback onPassage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (percussion, hands, pieces) = ref.watch(
      playerProvider.select(
        (d) => (d.isPercussion, d.hasMultipleStaves, d.hasDrumPiecesToFocus),
      ),
    );
    final document = ref.watch(notationProvider.select((n) => n.hasDocument));
    final passage = ref.watch(
      playerProvider.select((d) => canChoosePassage(d, document: document)),
    );
    final lesson = ref.watch(playerProvider.select((d) => d.lessonContext));
    if (lesson != null) {
      return _UnderTabs(
        EdgePanelBlocks([
          _ChosenByLesson(lesson),
          const _Metronome(),
          if (!percussion) const _NoteNames(hinted: false),
        ]),
      );
    }
    final blocks = EdgePanelBlocks([
      if (passage) _Passage(onTap: onPassage),
      if (!percussion && hands) const _Hands(),
      if (pieces) const _DrumPieces(),
      _Speed(
        hint: ref.watch(openPieceHoldsPlaceProvider)
            ? AppLocalizations.of(
                context,
              ).playSettingsSteps(ref.watch(practiceStepsProvider).free)
            : null,
      ),
      const _Metronome(),
      if (!percussion) const _NoteNames(),
    ]);
    // The list of pieces has a button beside its name, which needs that room.
    return pieces && !passage ? blocks : _UnderTabs(blocks);
  }
}

/// What the lesson decides for this run: said, not offered.
class _ChosenByLesson extends StatelessWidget {
  const _ChosenByLesson(this.lesson);

  final LessonContext lesson;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FactsCard(
      key: const Key('chosen-by-lesson'),
      title: l10n.playSettingsByLesson,
      facts: [
        (l10n.playSettingsHand, l10n.playSettingsHandValue(lesson.hands.name)),
        (
          l10n.playSpeedTitle,
          l10n.playSpeedPercent((lesson.speed * 100).round()),
        ),
        (l10n.playerWaitForMe, l10n.playSettingsYesNo('${lesson.waitMode}')),
      ],
    );
  }
}

/// The measures to practise, and the way to choose them.
class _Passage extends ConsumerWidget {
  const _Passage({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final (selective, from, to) = ref.watch(
      playerProvider.select(
        (d) => (d.isSelectiveRun, d.practiceStartMeasure, d.practiceEndMeasure),
      ),
    );
    return SettingRow(
      key: const Key('choose-passage'),
      icon: Icons.repeat,
      label: l10n.measureSelectTitle,
      value: selective && from != null && to != null
          ? passageName(l10n, (start: from, end: to))
          : l10n.playSettingsWholePiece,
      onTap: onTap,
    );
  }
}

/// Leaves the drawn distance between the names of the tabs and the settings.
class _UnderTabs extends StatelessWidget {
  const _UnderTabs(this.child);

  final Widget child;

  static double heightOf(BuildContext context) =>
      context.metrics.compact ? 9 : 11;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: heightOf(context)),
    child: child,
  );
}

/// The few settings worth a look before the first piece of an instrument.
class FirstTimeSettings extends ConsumerWidget {
  const FirstTimeSettings({
    super.key,
    required this.open,
    required this.onPlay,
  });

  final ValueChanged<MicrophonePlay> onPlay;

  final OpenSettingsPage open;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final (percussion, hands) = ref.watch(
      playerProvider.select((d) => (d.isPercussion, d.hasMultipleStaves)),
    );
    final compact = context.metrics.compact;
    Widget row(Widget child) => Padding(
      padding: EdgeInsets.only(bottom: compact ? 4 : 0),
      child: child,
    );
    return EdgePanelBlocks([
      if (!compact)
        Text(
          l10n.playSettingsFirstNote,
          style: context.type.muted(TextSize.s15),
        ),
      row(_InstrumentRow(open: open, onPlay: onPlay, short: true)),
      if (percussion) ...[
        row(_SoundRow(open: open)),
        _InvertedKit(hint: l10n.invertedKitHint),
      ] else if (hands)
        const _Hands(),
      _Speed(hint: l10n.playSpeedFirstHint),
      if (!percussion) const _NoteNames(),
      const _Metronome(),
    ]);
  }
}

/// What is on screen.
class DisplayTab extends ConsumerWidget {
  const DisplayTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final (percussion, keyboard, range) = ref.watch(
      playerProvider.select(
        (d) => (d.isPercussion, d.keyboardVisible, d.keyboardRange),
      ),
    );
    final player = ref.read(playerProvider.notifier);
    final prefs = ref.watch(playerPreferencesProvider);
    final choose = ref.read(playerPreferencesProvider.notifier);
    return _UnderTabs(
      EdgePanelBlocks([
        if (percussion)
          _InvertedKit(hint: l10n.invertedKitScoreHint)
        else ...[
          SettingSwitch(
            key: const Key('keyboard-visible'),
            title: l10n.keyboardShowTitle,
            value: keyboard,
            onChanged: player.setKeyboardVisible,
          ),
          SettingBlock(
            title: l10n.settingsCategoryKeyboardSize,
            hint: l10n.keyboardAutoHint,
            child: SettingSegments(
              key: const Key('keyboard-size'),
              values: KeyboardRangeMode.values,
              selected: range,
              labelOf: (mode) => mode == KeyboardRangeMode.auto
                  ? l10n.keyboardAutoShort
                  : mode.label,
              onSelected: player.setKeyboardRange,
            ),
          ),
        ],
        SettingBlock(
          title: l10n.settingsCategoryScoreSize,
          child: SettingSegments(
            key: const Key('score-size'),
            values: ScoreSize.values,
            selected: resolveScoreSize(
              prefs.scoreSize,
              isPhone: context.metrics.compact,
            ),
            labelOf: (size) => switch (size) {
              ScoreSize.small => l10n.scoreSizeSmall,
              ScoreSize.medium => l10n.scoreSizeMedium,
              ScoreSize.large => l10n.scoreSizeLarge,
            },
            onSelected: choose.setScoreSize,
          ),
        ),
        SettingBlock(
          title: l10n.settingsCategoryScoreTheme,
          hint: percussion ? null : l10n.scoreThemeHint,
          child: SettingSegments(
            key: const Key('score-background'),
            values: const [NotationTheme.paper, NotationTheme.dark],
            selected: prefs.notationTheme,
            labelOf: (theme) => switch (theme) {
              NotationTheme.paper => l10n.scoreThemePaper,
              NotationTheme.dark => l10n.scoreThemeDark,
            },
            onSelected: choose.setNotationTheme,
          ),
        ),
      ]),
    );
  }
}

/// What is heard, and what the app listens to.
class SoundTab extends ConsumerWidget {
  const SoundTab({super.key, required this.open, required this.onPlay});

  final ValueChanged<MicrophonePlay> onPlay;

  final OpenSettingsPage open;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final (percussion, connected, own, muted) = ref.watch(
      playerProvider.select(
        (d) => (
          d.isPercussion,
          d.instrumentSoundsItselfAvailable,
          d.instrumentSoundsItself,
          d.scoreAudioMuted,
        ),
      ),
    );
    final player = ref.read(playerProvider.notifier);
    return _UnderTabs(
      EdgePanelBlocks([
        Column(
          spacing: context.metrics.compact ? 8 : 10,
          children: [
            _SoundRow(open: open),
            _InstrumentRow(open: open, onPlay: onPlay),
            SettingRow(
              key: const Key('sound-output'),
              icon: Icons.volume_up,
              label: l10n.soundOutputTitle,
              value: _output(l10n, ref),
              onTap: () => open(PlaySettingsPage.output),
            ),
          ],
        ),
        SettingSwitch(
          key: const Key('instrument-sounds-itself'),
          title: percussion
              ? l10n.instrumentSoundsItselfDrums
              : l10n.instrumentSoundsItselfTitle,
          hint: connected
              ? l10n.instrumentSoundsItselfBody
              : l10n.instrumentSoundsItselfUnavailable,
          value: own,
          onChanged: connected
              ? (on) => player.setInstrumentSoundsItself(enabled: on)
              : null,
        ),
        SettingSwitch(
          key: const Key('score-audio-muted'),
          title: l10n.scoreAudioMutedTitle,
          hint: l10n.scoreAudioMutedBody,
          value: muted,
          onChanged: (on) => player.setScoreAudioMuted(muted: on),
        ),
        Padding(
          padding: EdgeInsets.only(top: context.metrics.compact ? 0 : 16),
          child: const _Delay(),
        ),
      ]),
    );
  }

  /// The chosen output, or the one the device uses where it alone decides.
  String _output(AppLocalizations l10n, WidgetRef ref) {
    final routing = ref.watch(audioRoutingProvider);
    if (!routing.canSelectDevice) {
      return routing.active?.name ?? l10n.soundOutputSystemDefault;
    }
    final chosen = ref.watch(
      playerPreferencesProvider.select((p) => p.audioOutput),
    );
    return routing.outputs.any((o) => o.name == chosen)
        ? chosen!
        : l10n.soundOutputSystemDefault;
  }
}

/// Said while only a part of a piece in progress is played: what it changes.
String? _partKept(AppLocalizations l10n, WidgetRef ref) {
  if (!ref.watch(openPieceHoldsPlaceProvider)) return null;
  // The kit pieces are in a set, which is a new one each time.
  final part = runPartOf(ref.watch(playerProvider));
  return switch (part) {
    null => null,
    (hand: null, muted: _) => l10n.playSettingsKitKept(runPartName(l10n, part)),
    _ => l10n.playSettingsHandKept,
  };
}

class _Hands extends ConsumerWidget {
  const _Hands();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final kept = _partKept(l10n, ref);
    return SettingBlock(
      title: l10n.prePlayHands,
      notice: kept,
      child: SettingSegments(
        key: const Key('hands'),
        values: const [Hand.both, Hand.left, Hand.right],
        selected: ref.watch(playerProvider.select((d) => d.selectedHands)),
        labelOf: (hand) => handLabel(l10n, hand),
        onSelected: (hand) {
          // Choosing a hand sends the piece back to its beginning.
          if (hand == ref.read(playerProvider).selectedHands) return;
          ref.read(playerProvider.notifier).setSelectedHands(hand);
        },
      ),
    );
  }
}

class _NoteNames extends ConsumerWidget {
  const _NoteNames({this.hinted = true});

  /// Whether to say where the names show.
  final bool hinted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return SettingBlock(
      title: l10n.readingAidTitle,
      hint: hinted ? l10n.readingAidSubtitle : null,
      child: SettingSegments(
        key: const Key('reading-aid-toggle'),
        values: NoteReadingAid.values,
        selected: ref.watch(playerProvider.select((d) => d.readingAid)),
        labelOf: (aid) => switch (aid) {
          NoteReadingAid.off => l10n.readingAidOff,
          NoteReadingAid.name => l10n.readingAidName,
        },
        onSelected: ref.read(playerProvider.notifier).setReadingAid,
      ),
    );
  }
}

class _Metronome extends ConsumerWidget {
  const _Metronome();

  @override
  Widget build(BuildContext context, WidgetRef ref) => SettingSwitch(
    key: const Key('metronome'),
    title: AppLocalizations.of(context).metronome,
    value: ref.watch(playerProvider.select((d) => d.metronomeEnabled)),
    onChanged: (_) => ref.read(playerProvider.notifier).toggleMetronome(),
  );
}

class _InvertedKit extends ConsumerWidget {
  const _InvertedKit({required this.hint});

  final String hint;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return SettingSwitch(
      key: const Key('inverted-kit-switch'),
      title: l10n.invertedKitLabel,
      hint: hint,
      value: ref.watch(playerProvider.select((d) => d.invertedKit)),
      onChanged: (on) =>
          ref.read(playerProvider.notifier).setInvertedKit(enabled: on),
    );
  }
}

/// The speed follows the finger here and reaches the piece when it lifts.
class _Speed extends ConsumerStatefulWidget {
  const _Speed({this.hint});

  final String? hint;

  @override
  ConsumerState<_Speed> createState() => _SpeedState();
}

class _SpeedState extends ConsumerState<_Speed> {
  double? _dragged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (applied, bpm) = ref.watch(
      playerProvider.select((d) => (d.speed, d.bpm)),
    );
    final speed = _dragged ?? applied;
    return SettingSlider(
      key: const Key('speed'),
      title: l10n.playSpeedTitle,
      detail: l10n.playSpeedBeats((bpm * speed).round()),
      valueText: l10n.playSpeedPercent((speed * 100).round()),
      value: speed,
      min: .25,
      max: 2,
      divisions: 7,
      mark: 1,
      startLabel: l10n.playSpeedPercent(25),
      endLabel: l10n.playSpeedPercent(200),
      hint: widget.hint,
      onChanged: (value) => setState(() => _dragged = value),
      onChangeEnd: (value) {
        ref.read(playerProvider.notifier).setSpeed(value);
        setState(() => _dragged = null);
      },
    );
  }
}

/// Between a sound leaving the app and reaching the ear.
class _Delay extends ConsumerStatefulWidget {
  const _Delay();

  @override
  ConsumerState<_Delay> createState() => _DelayState();
}

class _DelayState extends ConsumerState<_Delay> {
  double? _dragged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ms =
        _dragged ??
        ref.watch(playerProvider.select((d) => d.outputOffsetMs)).toDouble();
    return SettingSlider(
      key: const Key('sound-output-offset'),
      title: l10n.outputOffsetTitle,
      valueText: l10n.outputOffsetValue(ms.round()),
      value: ms,
      min: 0,
      max: kMaxOutputOffsetMs.toDouble(),
      divisions: kMaxOutputOffsetMs ~/ 10,
      startLabel: l10n.outputOffsetValue(0),
      endLabel: l10n.outputOffsetValue(kMaxOutputOffsetMs),
      hint: l10n.outputOffsetHint,
      onChanged: (value) => setState(() => _dragged = value),
      onChangeEnd: (value) {
        ref.read(playerProvider.notifier).setOutputOffsetMs(value.round());
        setState(() => _dragged = null);
      },
    );
  }
}

class _SoundRow extends ConsumerWidget {
  const _SoundRow({required this.open});

  final OpenSettingsPage open;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final percussion = ref.watch(playerProvider.select((d) => d.isPercussion));
    final id = percussion
        ? ref.watch(selectedKitProvider)
        : ref.watch(selectedPianoProvider);
    final name = ref
        .watch(pianoCatalogProvider)
        .where((sound) => sound.id == id)
        .firstOrNull
        ?.label;
    return SettingRow(
      key: const Key('instrument-sound'),
      icon: Icons.graphic_eq,
      label: percussion ? l10n.settingsCategoryKit : l10n.settingsCategoryPiano,
      value: name ?? l10n.kitPickerEmpty,
      onTap: () => open(PlaySettingsPage.sound),
    );
  }
}

/// Says what the app listens to, and opens the choice.
class _InstrumentRow extends ConsumerWidget {
  const _InstrumentRow({
    required this.open,
    required this.onPlay,
    this.short = false,
  });

  /// The microphone was set up, and the player plays with it.
  final ValueChanged<MicrophonePlay> onPlay;

  final OpenSettingsPage open;

  /// Without the way the instrument was chosen.
  final bool short;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final (percussion, device, targets) = ref.watch(
      playerProvider.select(
        (d) => (d.isPercussion, d.connectedDevice, d.calibrationTargets),
      ),
    );
    final microphoneOffered =
        !percussion && ref.watch(acousticInputEnabledProvider);
    final microphone =
        !percussion &&
        ref.watch(effectivePlayerInputSourceProvider) ==
            PlayerInputSource.microphone;
    return SettingRow(
      key: const Key('instrument'),
      icon: switch ((microphone, percussion)) {
        (true, _) => Icons.mic,
        (_, true) => Icons.tune,
        _ => Icons.piano,
      },
      label: percussion ? l10n.inputRowDrums : l10n.inputRowPiano,
      connected: device != null && !microphone,
      value: switch (device) {
        _ when microphone => l10n.inputMicTitle,
        null => percussion ? l10n.inputDrumsNone : l10n.inputPianoNone,
        _ when percussion => _drums(l10n, ref, targets),
        final device => _piano(l10n, ref, device),
      },
      onTap: () async {
        if (!microphoneOffered) return open(PlaySettingsPage.instrument);
        switch (await openInputChoice(context)) {
          case InputChoice.cable:
            open(PlaySettingsPage.instrument);
          case InputChoice.playFree:
            onPlay(MicrophonePlay.free);
          case InputChoice.playWaiting:
            onPlay(MicrophonePlay.waiting);
          case null:
        }
      },
    );
  }

  String _drums(AppLocalizations l10n, WidgetRef ref, List<String> targets) {
    final mapping = ref.watch(activeDrumMappingProvider);
    final calibrated =
        targets.isNotEmpty &&
        targets.every(
          (id) =>
              mapping.byPiece.containsKey(id) || mapping.absent.contains(id),
        );
    return calibrated && !short
        ? l10n.inputDrumsCalibrated
        : l10n.inputDrumsConnected;
  }

  String _piano(AppLocalizations l10n, WidgetRef ref, String device) {
    final chosen = ref.watch(
      playerPreferencesProvider.select((p) => p.midiPort),
    );
    if (short) return l10n.midiConnected;
    return chosen == device ? device : l10n.inputPianoAuto;
  }
}

class _DrumPieces extends ConsumerWidget {
  const _DrumPieces();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final data = ref.watch(playerProvider);
    final player = ref.read(playerProvider.notifier);
    final kept = _partKept(l10n, ref);
    // Same pieces and same order as the kit on screen.
    final pieces = [
      for (final lane in data.presentedDrumLanes)
        (id: drumPieceIdOfLane(lane), label: kitPieceLabel(l10n, lane)),
      if (data.hasKickPedal) (id: kKickPieceId, label: l10n.kitPieceKick),
    ];
    final compact = context.metrics.compact;
    final muted = context.type.muted(compact ? TextSize.s12 : TextSize.s14);
    final list = SettingBlock(
      title: l10n.drumFocusTitle,
      gap: compact ? 3 : 5,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, piece) in pieces.indexed) ...[
            if (index > 0) const Divider(height: 0),
            KitPieceRow(
              key: Key('drum-focus-${piece.id}'),
              shape: kitPieceShapeOf(piece.id),
              label: piece.label,
              checked:
                  !data.mutedDrumPieces.contains(piece.id) &&
                  !data.unplayablePieces.contains(piece.id),
              onToggle: data.unplayablePieces.contains(piece.id)
                  ? null
                  : () => data.mutedDrumPieces.contains(piece.id)
                        ? player.unmuteDrumPiece(piece.id)
                        : player.muteDrumPiece(piece.id),
              onlyLabel: l10n.drumFocusSolo,
              onlySemanticLabel: l10n.drumFocusOnly(piece.label),
              onOnly: data.unplayablePieces.contains(piece.id)
                  ? null
                  : () => player.soloDrumPiece(piece.id),
            ),
          ],
          if (kept != null)
            Padding(
              padding: EdgeInsets.only(top: compact ? 7 : 20),
              child: SettingNotice(kept),
            )
          else if (!compact)
            Padding(
              padding: const EdgeInsets.only(top: Gaps.sm),
              child: Text(l10n.drumFocusHint, style: muted),
            ),
          SizedBox(height: compact ? 7 : (kept == null ? 20 : 0)),
          // Why some rows are out of reach, said once.
          if (pieces.any((p) => data.unplayablePieces.contains(p.id)))
            Padding(
              padding: const EdgeInsets.only(top: Gaps.xs),
              child: Text(
                key: const Key('drum-focus-absent-hint'),
                l10n.drumFocusAbsentHint,
                style: muted,
              ),
            ),
        ],
      ),
    );
    return Stack(
      children: [
        _UnderTabs(list),
        PositionedDirectional(
          top: 0,
          end: 0,
          height: CymbraMetrics.touch,
          child: PanelLink(
            key: const Key('drum-focus-all'),
            label: l10n.drumFocusAll,
            bottom: compact ? 8 : 0,
            onPressed: player.clearDrumFocus,
          ),
        ),
      ],
    );
  }
}
