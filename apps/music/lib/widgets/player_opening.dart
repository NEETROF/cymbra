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

import '../components/opening_message.dart';
import '../l10n/gen/app_localizations.dart';
import '../screens/play_settings_panel.dart';
import '../state/best_score.dart';
import '../state/coaching_notifier.dart';
import '../state/drum_kit.dart';
import '../state/notation_notifier.dart';
import '../state/player_data.dart';
import '../state/player_input_source.dart';
import '../state/player_notifier.dart';
import '../state/player_preferences.dart';
import '../state/player_setup.dart';
import '../state/score_catalog.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/redesign_theme.dart';
import 'kit_piece_labels.dart';
import 'reading_aid.dart';

/// Decides, once per opening, how a piece starts (change:
/// open-music-pieces-directly): on its settings the first time an instrument is
/// used on this device, on the guided tour the next time, otherwise ready at its
/// first note.
class PlayerOpeningListener extends ConsumerStatefulWidget {
  const PlayerOpeningListener({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<PlayerOpeningListener> createState() =>
      _PlayerOpeningListenerState();
}

class _PlayerOpeningListenerState extends ConsumerState<PlayerOpeningListener> {
  bool _opened = false;

  @override
  void initState() {
    super.initState();
    // The piece is usually loaded before this screen is there.
    WidgetsBinding.instance.addPostFrameCallback((_) => _open());
  }

  void _open() {
    if (!mounted || _opened) return;
    final setup = ref.read(playerSetupNotifierProvider);
    final coaching = ref.read(coachingProvider);
    final data = ref.read(playerProvider);
    if (!setup.loaded ||
        !coaching.loaded ||
        !ref.read(notationProvider).hasDocument ||
        data.measureStartMs.isEmpty) {
      return;
    }
    _opened = true;
    if (!setup.isDone(percussion: data.isPercussion)) {
      openPlaySettings(context, ref, firstTime: true);
    } else if (coaching.tourWaiting) {
      ref.read(coachingProvider.notifier).startPlayerTour();
    } else {
      ref.read(playerProvider.notifier).arm();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref
      ..listen(playerSetupNotifierProvider, (_, _) => _open())
      ..listen(coachingProvider.select((c) => c.loaded), (_, _) => _open())
      ..listen(notationProvider.select((n) => n.hasDocument), (_, _) => _open())
      ..listen(
        playerProvider.select((d) => d.measureStartMs.isNotEmpty),
        (_, _) => _open(),
      );
    return widget.child;
  }
}

/// What starts the piece, over it while it waits: the first notes, or the
/// instrument to plug in.
///
/// Drawings: `Refonte-ouverture-*`, `Refonte-ouverture-sans-clavier-*`,
/// `Refonte-batterie-ouverture-*`.
class PlayerOpeningOverlay extends ConsumerStatefulWidget {
  const PlayerOpeningOverlay({super.key});

  @override
  ConsumerState<PlayerOpeningOverlay> createState() =>
      _PlayerOpeningOverlayState();
}

class _PlayerOpeningOverlayState extends ConsumerState<PlayerOpeningOverlay> {
  /// The player chose to play on the screen, without an instrument.
  bool _onScreen = false;

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(playerProvider);
    if (!data.armed) return const SizedBox.shrink();
    final compact = context.metrics.compact;
    final alignment = data.isPercussion
        ? Alignment.topCenter
        : Alignment.topLeft;
    final unplugged =
        !_onScreen &&
        !data.midiConnected &&
        ref.watch(effectivePlayerInputSourceProvider) == PlayerInputSource.midi;
    // The message lies on the notes, so it takes their background: a score has
    // its own, which does not follow the app.
    final brightness = switch (data.mode) {
      RenderMode.synthesia || RenderMode.stage => Theme.of(context).brightness,
      _ =>
        ref.watch(playerPreferencesProvider.select((p) => p.notationTheme)) ==
                NotationTheme.paper
            ? Brightness.light
            : Brightness.dark,
    };
    return Theme(
      data: redesignThemeData(brightness, context.metrics),
      child: Builder(
        builder: (context) => Align(
          alignment: alignment,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 16 : 28,
              vertical: switch ((compact, data.isPercussion)) {
                (true, true) => 18,
                (true, false) => 12,
                (false, true) => 52,
                (false, false) => 36,
              },
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: alignment,
              child: unplugged ? _unplugged(data) : _ready(context, data),
            ),
          ),
        ),
      ),
    );
  }

  Widget _unplugged(PlayerData data) {
    final l10n = AppLocalizations.of(context);
    final percussion = data.isPercussion;
    return OpeningMessage(
      key: const Key('opening-unplugged'),
      title: percussion
          ? l10n.openingUnpluggedDrums
          : l10n.openingUnpluggedPiano,
      text: percussion
          ? l10n.openingUnpluggedDrumsBody
          : l10n.openingUnpluggedPianoBody,
      onCard: percussion,
      actions: [
        FilledButton.icon(
          key: const Key('opening-on-screen'),
          onPressed: _playOnScreen,
          icon: const Icon(Icons.piano),
          label: Text(l10n.openingOnScreen),
        ),
        ElevatedButton.icon(
          key: const Key('opening-help'),
          onPressed: () =>
              openPlaySettings(context, ref, page: PlaySettingsPage.instrument),
          icon: const Icon(Icons.usb),
          label: Text(l10n.openingHelp),
        ),
      ],
    );
  }

  Widget _ready(BuildContext context, PlayerData data) {
    final l10n = AppLocalizations.of(context);
    final percussion = data.isPercussion;
    final id = ref.watch(selectedScoreProvider)?.catalogId;
    final best = id == null
        ? null
        : ref.watch(bestScoreProvider(id)).valueOrNull;
    return OpeningMessage(
      key: const Key('opening-ready'),
      title: percussion ? l10n.openingDrumsTitle : _notes(l10n, data),
      text: percussion
          ? _pieces(l10n, data)
          : context.metrics.compact
          ? l10n.openingOrButtonShort
          : l10n.openingOrButton,
      best: best == null
          ? null
          : (
              label: l10n.openingBestScore,
              value: l10n.playSpeedPercent(best.round()),
              fraction: best / 100,
            ),
      onCard: percussion,
      actions: [
        ElevatedButton.icon(
          key: const Key('opening-settings'),
          onPressed: () => openPlaySettings(context, ref),
          icon: const Icon(Icons.tune),
          label: Text(l10n.openingSettings),
        ),
      ],
    );
  }

  /// "Play C / to start", as long as the chord can be read at a glance. The
  /// title font has no sharp sign of its own.
  String _notes(AppLocalizations l10n, PlayerData data) {
    final naming = namingConventionOf(context);
    final names = expectedNoteNames(
      data,
      solfege: naming.solfege,
      frenchRe: naming.frenchRe,
    );
    final low = (names.keys.toList()..sort())
        .map((p) => names[p]!.replaceAll('♯', '#'))
        .toSet();
    final first = low.isEmpty || low.length > 3
        ? l10n.openingPlayNotes
        : l10n.openingPlayNote(low.join(', '));
    return '$first\n${l10n.openingToStart}';
  }

  String _pieces(AppLocalizations l10n, PlayerData data) {
    final pieces = {
      for (final surface in data.expectedDrumSurfaces)
        surface == kPedalSurface
            ? l10n.kitPieceKick
            : kitPieceLabel(l10n, data.drumLanes[surface]),
    }.toList();
    return switch (pieces) {
      [] => l10n.openingOrButton,
      [final only] => l10n.openingDrumsOne(only),
      [...final others, final last] => l10n.openingDrumsTwo(
        others.join(', '),
        last.toLowerCase(),
      ),
    };
  }

  /// The full score has nothing to press: the staff has a keyboard under it.
  void _playOnScreen() {
    final player = ref.read(playerProvider.notifier);
    final data = ref.read(playerProvider);
    if (!data.isPercussion) {
      if (data.mode == RenderMode.partition) player.setMode(RenderMode.staff);
      player.setKeyboardVisible(true);
    }
    setState(() => _onScreen = true);
  }
}
