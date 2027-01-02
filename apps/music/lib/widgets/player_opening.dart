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

import '../components/opening_bar.dart';
import '../components/opening_message.dart';
import '../components/opening_strip.dart';
import '../l10n/gen/app_localizations.dart';
import '../screens/play_settings_panel.dart';
import '../state/best_score.dart';
import '../state/coaching_notifier.dart';
import '../state/drum_kit.dart';
import '../state/new_ornaments.dart';
import '../state/notation_notifier.dart';
import '../state/note_label.dart';
import '../state/player_data.dart';
import '../state/player_input_source.dart';
import '../state/player_notifier.dart';
import '../state/player_setup.dart';
import '../state/playing_on_screen.dart';
import '../state/score_catalog.dart';
import '../theme/cymbra_metrics.dart';
import 'kit_piece_labels.dart';
import 'reading_aid.dart';

/// Decides, once per opening, how a piece starts (change:
/// open-music-pieces-directly). The signs it brings are explained first; then, on
/// its settings the first time an instrument is used on this device, on the guided
/// tour the next time, otherwise ready at its first note.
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
    ref.read(newOrnamentsProvider.notifier).look();
    if (ref.read(newOrnamentsProvider).isEmpty) _start();
  }

  void _start() {
    if (!mounted) return;
    final PlayerData(:isPercussion, :lessonContext) = ref.read(playerProvider);
    if (lessonContext != null) {
      // The lesson has chosen the settings, and is no time for a tour.
      ref.read(playerProvider.notifier).arm();
    } else if (!ref
        .read(playerSetupNotifierProvider)
        .isDone(percussion: isPercussion)) {
      openPlaySettings(context, ref, firstTime: true);
    } else if (ref.read(coachingProvider).tourWaiting) {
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
      ..listen(newOrnamentsProvider.select((o) => o.isEmpty), (_, none) {
        // The last new sign was read.
        if (none && _opened) _start();
      })
      ..listen(notationProvider.select((n) => n.hasDocument), (_, _) => _open())
      ..listen(
        playerProvider.select((d) => d.measureStartMs.isNotEmpty),
        (_, _) => _open(),
      );
    return widget.child;
  }
}

/// Where the message of a waiting piece is written.
enum OpeningPlace {
  /// On its card over the kit, and the strokes that fall on it.
  over,

  /// On a bar at the top of the falling notes: over the farthest ones, far from
  /// those to play first.
  top,

  /// On the row at the foot of the sheet, where it covers no note.
  foot,

  /// On a bar at the very bottom of the screen: over the kit of a phone, over
  /// the last lines of a page.
  bar,
}

OpeningPlace openingPlaceOf(PlayerData data, {required bool phone}) =>
    switch (data.mode) {
      RenderMode.staff when data.isPercussion && phone => OpeningPlace.bar,
      RenderMode.staff => OpeningPlace.foot,
      // A phone shows the staff instead of the page, with nothing under it.
      RenderMode.partition => phone ? OpeningPlace.foot : OpeningPlace.bar,
      RenderMode.synthesia when !data.isPercussion => OpeningPlace.top,
      RenderMode.synthesia || RenderMode.stage => OpeningPlace.over,
    };

/// What starts the piece, over the falling notes or the kit while it waits: the
/// first notes, or the instrument to plug in.
///
/// Drawings: `Refonte-ouverture-*`, `Refonte-ouverture-sans-clavier-*`,
/// `Refonte-batterie-ouverture-*`.
class PlayerOpeningOverlay extends ConsumerWidget {
  const PlayerOpeningOverlay({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(playerProvider);
    // Listened to on every view, so that the choice lasts as long as the screen.
    final onScreen = ref.watch(playingOnScreenProvider);
    if (!data.armed) return const SizedBox.shrink();
    return switch (openingPlaceOf(data, phone: context.metrics.compact)) {
      OpeningPlace.top => OpeningBar(
        atTop: true,
        child: _strip(context, ref, data, onCard: true),
      ),
      OpeningPlace.over => _drumCard(context, ref, data, onScreen: onScreen),
      OpeningPlace.foot || OpeningPlace.bar => const SizedBox.shrink(),
    };
  }

  Widget _drumCard(
    BuildContext context,
    WidgetRef ref,
    PlayerData data, {
    required bool onScreen,
  }) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final unplugged = _isUnplugged(ref, data, onScreen: onScreen);
    final best = unplugged ? null : _bestScore(ref);
    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: compact
            ? const EdgeInsets.symmetric(horizontal: 16, vertical: 18)
            : const EdgeInsets.symmetric(horizontal: 28, vertical: 52),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.topCenter,
          child: OpeningMessage(
            key: Key(unplugged ? 'opening-unplugged' : 'opening-ready'),
            title: unplugged
                ? l10n.openingUnpluggedDrums
                : l10n.openingDrumsTitle,
            text: unplugged
                ? l10n.openingUnpluggedDrumsBody
                : _pieces(l10n, data),
            best: best == null
                ? null
                : (
                    label: l10n.openingBestScore,
                    value: l10n.playSpeedPercent(best.round()),
                    fraction: best / 100,
                  ),
            actions: unplugged
                ? _unpluggedActions(context, ref, l10n)
                : _readyActions(context, ref, l10n),
          ),
        ),
      ),
    );
  }
}

/// The row at the foot of the sheet of a staff: the [hands], and what starts the
/// piece while it waits. The staff keeps `OpeningStrip.heightOf` free for it, on
/// every bar: the music does not move when the piece starts.
///
/// Drawings: `Refonte-ouverture-portee-*`, `Refonte-batterie-ouverture-portee-*`.
class PlayerSheetFoot extends ConsumerWidget {
  const PlayerSheetFoot({super.key, this.hands});

  final Widget? hands;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(playerProvider);
    final compact = context.metrics.compact;
    return SizedBox(
      height: OpeningStrip.heightOf(context),
      child: Padding(
        padding: compact
            ? const EdgeInsets.only(left: 12, right: 10)
            : EdgeInsets.only(left: hands == null ? 28 : 24, right: 20),
        child: LayoutBuilder(
          builder: (context, constraints) => Row(
            children: [
              if (hands case final hands?) ...[
                // Very large text: the hands leave half of the row.
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: constraints.maxWidth * (data.armed ? .48 : 1),
                  ),
                  child: FittedBox(fit: BoxFit.scaleDown, child: hands),
                ),
                SizedBox(width: compact ? Gaps.xl : 36),
              ],
              if (data.armed) Expanded(child: _strip(context, ref, data)),
            ],
          ),
        ),
      ),
    );
  }
}

/// The bar at the very bottom of the screen, while the piece waits.
///
/// Drawings: `Refonte-batterie-ouverture-portee-*-mobile`,
/// `Refonte-ouverture-partition-*`, `Refonte-batterie-ouverture-partition-*`.
class PlayerOpeningBar extends ConsumerWidget {
  const PlayerOpeningBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(playerProvider);
    final phone = context.metrics.compact;
    if (!data.armed || openingPlaceOf(data, phone: phone) != OpeningPlace.bar) {
      return const SizedBox.shrink();
    }
    return OpeningBar(child: _strip(context, ref, data, onCard: true));
  }
}

/// The message on one row.
OpeningStrip _strip(
  BuildContext context,
  WidgetRef ref,
  PlayerData data, {
  bool onCard = false,
}) {
  final l10n = AppLocalizations.of(context);
  final percussion = data.isPercussion;
  if (_isUnplugged(ref, data, onScreen: ref.watch(playingOnScreenProvider))) {
    return OpeningStrip(
      key: const Key('opening-unplugged'),
      title: percussion
          ? l10n.openingUnpluggedDrums
          : l10n.openingUnpluggedPiano,
      sentences: percussion
          ? [
              l10n.openingUnpluggedDrumsStrip,
              l10n.openingUnpluggedDrumsStripShort,
            ]
          : [l10n.openingUnpluggedStrip, l10n.openingUnpluggedStripShort],
      actions: _unpluggedActions(context, ref, l10n),
      onCard: onCard,
    );
  }
  final best = percussion ? null : _bestScore(ref);
  return OpeningStrip(
    key: const Key('opening-ready'),
    title: percussion
        ? l10n.openingDrumsTitle
        : _notesToStart(context, l10n, data),
    sentences: percussion
        ? [_pieces(l10n, data), l10n.openingOrButtonShort]
        : best == null
        ? [l10n.openingOrButton, l10n.openingOrButtonShort]
        : [l10n.openingBestScoreLine(l10n.playSpeedPercent(best.round()))],
    actions: _readyActions(context, ref, l10n),
    onCard: onCard,
  );
}

/// The pieces of the kit to strike first.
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

bool _isUnplugged(WidgetRef ref, PlayerData data, {required bool onScreen}) =>
    !onScreen &&
    !data.midiConnected &&
    ref.watch(effectivePlayerInputSourceProvider) == PlayerInputSource.midi;

/// The best score of the piece, from 0 to 100, when there is one.
double? _bestScore(WidgetRef ref) {
  final id = ref.watch(selectedScoreProvider)?.catalogId;
  return id == null ? null : ref.watch(bestScoreProvider(id)).valueOrNull;
}

/// "Play C to start", as long as the chord can be read at a glance. The
/// title font has no sharp sign of its own.
String _notesToStart(
  BuildContext context,
  AppLocalizations l10n,
  PlayerData data,
) {
  final naming = namingConventionOf(context);
  final names = expectedNoteNames(
    data,
    solfege: naming.solfege,
    frenchRe: naming.frenchRe,
  );
  final low = (names.keys.toList()..sort())
      .map((p) => inTextFont(names[p]!))
      .toSet();
  final play = low.isEmpty || low.length > 3
      ? l10n.openingPlayNotes
      : l10n.openingPlayNote(low.join(', '));
  return '$play ${l10n.openingToStart}';
}

List<OpeningAction> _unpluggedActions(
  BuildContext context,
  WidgetRef ref,
  AppLocalizations l10n,
) => [
  OpeningAction(
    key: const Key('opening-on-screen'),
    icon: Icons.piano,
    label: l10n.openingOnScreen,
    onPressed: () => _playOnScreen(ref),
    main: true,
  ),
  OpeningAction(
    key: const Key('opening-help'),
    icon: Icons.usb,
    label: l10n.openingHelp,
    onPressed: () =>
        openPlaySettings(context, ref, page: PlaySettingsPage.instrument),
  ),
];

List<OpeningAction> _readyActions(
  BuildContext context,
  WidgetRef ref,
  AppLocalizations l10n,
) => [
  OpeningAction(
    key: const Key('opening-settings'),
    icon: Icons.tune,
    label: l10n.openingSettings,
    onPressed: () => openPlaySettings(context, ref),
  ),
];

/// The full score has nothing to press: the staff has a keyboard under it.
void _playOnScreen(WidgetRef ref) {
  final player = ref.read(playerProvider.notifier);
  final data = ref.read(playerProvider);
  if (!data.isPercussion) {
    if (data.mode == RenderMode.partition) player.setMode(RenderMode.staff);
    player.setKeyboardVisible(true);
  }
  ref.read(playingOnScreenProvider.notifier).choose();
}
