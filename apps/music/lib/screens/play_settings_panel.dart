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
import '../components/edge_panel.dart';
import '../l10n/gen/app_localizations.dart';
import 'measure_select_screen.dart';
import '../state/audio_routing.dart';
import '../state/player_notifier.dart';
import '../state/player_setup.dart';
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/redesign_theme.dart';
import '../widgets/play_setting_choices.dart';
import '../widgets/play_setting_tabs.dart';
import '../widgets/sound_output_listener.dart';
import 'microphone_setup_screen.dart';

/// What the panel shows: the three tabs, or one page of choices.
enum PlaySettingsPage { tabs, sound, instrument, output }

/// How the settings were left: to go on with the piece or not, to play with the
/// microphone that was just set up, or to choose a passage.
typedef _Leaving = ({bool resume, MicrophonePlay? play, bool passage});

/// Opens the play settings beside the piece, which waits meanwhile (change:
/// open-music-pieces-directly). Every setting applies at once.
///
/// [firstTime] is the short version shown before the first piece of an
/// instrument. Leaving it in any way counts as having been through it.
Future<void> openPlaySettings(
  BuildContext context,
  WidgetRef ref, {
  bool firstTime = false,
  PlaySettingsPage page = PlaySettingsPage.tabs,
}) async {
  // Read before the panel opens: the caller may be the opening message, which
  // leaves the screen as soon as the piece stops waiting for its first note.
  final player = ref.read(playerProvider.notifier);
  final setup = ref.read(playerSetupNotifierProvider.notifier);
  final piece = ModalRoute.of(context);
  final navigator = Navigator.of(context);
  final percussion = ref.read(playerProvider).isPercussion;
  player.pauseForSettings();
  final leaving = await showGeneralDialog<_Leaving>(
    context: context,
    barrierDismissible: !firstTime,
    barrierLabel: AppLocalizations.of(context).playSettingsClose,
    barrierColor: Colors.transparent,
    transitionDuration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 220),
    pageBuilder: (_, _, _) => RedesignTheme(
      child: SoundOutputListener(
        child: PlaySettingsPanel(firstTime: firstTime, page: page),
      ),
    ),
    // The panel moves by itself.
    transitionBuilder: (_, _, _, child) => child,
  );
  if (firstTime) setup.markDone(percussion: percussion);
  // The piece itself was left meanwhile: its player is gone with it.
  if (piece != null && !piece.isActive) return;
  if (leaving?.passage ?? false) {
    // Choosing a passage never starts the piece again by itself.
    player.pauseForSettings();
    await navigator.push(measureSelectRoute());
    if (piece != null && !piece.isActive) return;
  }
  player.leaveSettings(resume: leaving?.resume ?? false);
  if (leaving?.play case final play?) {
    player.playWithMicrophone(waitMode: play == MicrophonePlay.waiting);
  }
}

/// The play settings: three tabs, and the pages of choices they lead to.
///
/// Drawings: `Refonte-reglages-jouer-*`, `Refonte-reglages-affichage-*`,
/// `Refonte-reglages-son-*`, `Refonte-reglages-premiere-fois-*`, and the same
/// ones for the drums.
class PlaySettingsPanel extends ConsumerStatefulWidget {
  const PlaySettingsPanel({
    super.key,
    required this.firstTime,
    this.page = PlaySettingsPage.tabs,
  });

  final bool firstTime;
  final PlaySettingsPage page;

  @override
  ConsumerState<PlaySettingsPanel> createState() => _PlaySettingsPanelState();
}

class _PlaySettingsPanelState extends ConsumerState<PlaySettingsPanel>
    with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 3, vsync: this);
  late PlaySettingsPage _page = widget.page;

  @override
  void initState() {
    super.initState();
    _tabs.addListener(() => setState(() {}));
    // A desktop does not say when an output appears.
    unawaited(ref.read(audioRoutingProvider.notifier).refresh());
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _show(PlaySettingsPage page) => setState(() => _page = page);

  void _leave({required bool resume}) => Navigator.of(
    context,
  ).pop<_Leaving>((resume: resume, play: null, passage: false));

  /// The setup of the microphone ended on "play": nothing is left to set here.
  void _play(MicrophonePlay play) {
    if (!mounted) return;
    Navigator.of(
      context,
    ).pop<_Leaving>((resume: true, play: play, passage: false));
  }

  void _choosePassage() => Navigator.of(
    context,
  ).pop<_Leaving>((resume: false, play: null, passage: true));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final onTabs = _page == PlaySettingsPage.tabs;
    return PopScope(
      canPop: onTabs,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _show(PlaySettingsPage.tabs);
      },
      child: switch (_page) {
        PlaySettingsPage.tabs => _settings(l10n),
        PlaySettingsPage.sound => _choices(
          title: ref.watch(playerProvider.select((d) => d.isPercussion))
              ? l10n.settingsCategoryKit
              : l10n.settingsCategoryPiano,
          child: const SoundChoices(),
        ),
        PlaySettingsPage.instrument => _choices(
          title: ref.watch(playerProvider.select((d) => d.isPercussion))
              ? l10n.inputRowDrums
              : l10n.inputRowPiano,
          child: InstrumentChoices(onPlay: _play),
        ),
        PlaySettingsPage.output => _choices(
          title: l10n.soundOutputTitle,
          child: const OutputChoices(),
        ),
      },
    );
  }

  Widget _settings(AppLocalizations l10n) {
    final close = IconButton(
      key: const Key('play-settings-close'),
      tooltip: widget.firstTime
          ? l10n.playSettingsFirstSkip
          : l10n.playSettingsClose,
      onPressed: () => _leave(resume: false),
      icon: const Icon(Icons.close),
    );
    return EdgePanel(
      semanticLabel: l10n.playSettingsLabel,
      header: widget.firstTime
          ? EdgePanelTitle(title: l10n.playSettingsFirstTitle, close: close)
          : EdgePanelTabs(
              controller: _tabs,
              labels: [
                l10n.playSettingsTabPlay,
                l10n.playSettingsTabDisplay,
                l10n.playSettingsTabSound,
              ],
              close: close,
            ),
      footer: ButtonScale(
        size: context.metrics.compact ? ButtonSize.small : ButtonSize.large,
        child: FilledButton.icon(
          key: const Key('play-settings-done'),
          onPressed: () => _leave(resume: true),
          icon: const Icon(Icons.play_arrow),
          label: Text(
            widget.firstTime
                ? l10n.playSettingsFirstStart
                : l10n.playSettingsResume,
          ),
        ),
      ),
      gap: switch ((context.metrics.compact, widget.firstTime)) {
        (true, true) => 9,
        (true, false) => 0,
        (false, true) => 8,
        (false, false) => 18,
      },
      child: widget.firstTime
          ? FirstTimeSettings(open: _show, onPlay: _play)
          : switch (_tabs.index) {
              0 => PlayTab(onPassage: _choosePassage),
              1 => const DisplayTab(),
              _ => SoundTab(open: _show, onPlay: _play),
            },
    );
  }

  Widget _choices({required String title, required Widget child}) => EdgePanel(
    semanticLabel: title,
    header: EdgePanelTitle(
      title: title,
      back: IconButton(
        key: const Key('play-settings-back'),
        tooltip: AppLocalizations.of(context).playSettingsBack,
        onPressed: () => _show(PlaySettingsPage.tabs),
        icon: const Icon(Icons.arrow_back),
      ),
    ),
    child: child,
  );
}
