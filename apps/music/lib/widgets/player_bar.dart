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

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../components/buttons.dart';
import '../components/piece_heading.dart';
import '../components/player_controls.dart';
import '../components/text_height.dart';
import '../l10n/gen/app_localizations.dart';
import '../layout/device_class.dart';
import '../screens/play_settings_panel.dart';
import '../state/daily_session.dart';
import '../state/player_data.dart';
import '../state/player_input_source.dart';
import '../state/player_notifier.dart';
import '../state/score_catalog.dart';
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'coach_target.dart';
import 'live_score.dart';
import 'session_ring.dart';

/// Width under which a window has no room for the words of the bar.
const double _kWordsWidth = 1100;

/// The same with larger text, before what the words and the title gain.
const double _kLargeWordsWidth = 1000;

/// What is left for the title in a window of that width.
const double _kTitleWidth = 200;

/// What drives the piece on the larger screens, without the waiting.
const double _kDriveWidth = 270;

/// Where what drives the piece begins at the soonest beside icons, as far as
/// the views allow: the title and the measure need the room before it.
const double _kDriveLeftBesideIcons = 340;

/// Between the ring of today's session and what follows it.
const double _kRingGap = 16;

/// The bar of the player: the piece, what drives it, the view and the settings.
///
/// Each part watches its own slice, so the frames of the piece never rebuild
/// the bar.
///
/// Drawings: `Refonte-lecteur-*`, `Refonte-batterie-cascade-*`.
class PlayerBar extends ConsumerWidget {
  const PlayerBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final compact = context.metrics.compact;
    final percussion = ref.watch(playerProvider.select((d) => d.isPercussion));
    // The cascade, the stage and the kit under the drum staff carry the score
    // themselves on a large screen.
    final scoreHere =
        compact ||
        ref.watch(
          playerProvider.select(
            (d) =>
                d.mode == RenderMode.partition ||
                (d.mode == RenderMode.staff && !d.isPercussion),
          ),
        );
    // Its place is kept once the piece is done: nothing moves while playing.
    final ring = ref.watch(piecePracticeProvider.select((p) => p != null));
    return LayoutBuilder(
      builder: (context, box) {
        if (!compact && box.maxWidth < kNarrowWidth) {
          // The kit leaves no room for the score of a drum piece.
          return _TwoLines(
            percussion: percussion,
            score: scoreHere || percussion,
            ring: ring,
          );
        }
        final places = _Places.of(
          context,
          width: box.maxWidth,
          percussion: percussion,
          ring: ring,
        );
        return compact
            ? _PhoneLine(places)
            : _WideLine(places, score: scoreHere);
      },
    );
  }
}

/// Where the parts of a bar on one line stand.
class _Places {
  const _Places({
    required this.iconsOnly,
    required this.driveLeft,
    required this.scoreRoom,
    required this.ring,
  });

  /// What drives the piece stands in the middle, or as near to it as the two
  /// sides allow.
  factory _Places.of(
    BuildContext context, {
    required double width,
    required bool percussion,
    required bool ring,
  }) {
    final wait = AppLocalizations.of(context).playerWaitForMe;
    if (context.metrics.compact) {
      final beside =
          width -
          _Views.widthOf(percussion ? 3 : 2, iconsOnly: true) -
          50 -
          274 -
          6 -
          (ring ? CymbraMetrics.touch + Gaps.md : 0);
      // The score ("100 %" at most, and its margin) stands beside the views.
      final score = isTextEnlarged(context) ? 72.0 : 66.0;
      final left = math.max(
        0.0,
        math.min(percussion ? 178.0 : 188.0, beside - score),
      );
      return _Places(
        iconsOnly: true,
        driveLeft: left,
        scoreRoom: math.max(0, beside - left - Gaps.md),
        ring: ring,
      );
    }
    final ringRoom = ring ? CymbraMetrics.touch + _kRingGap : 0.0;
    final waitWidth = BarToggle.widthOf(context, wait);
    final growth =
        waitWidth -
        BarToggle.widthOf(context, wait, scaler: TextScaler.noScaling);
    final textScale = MediaQuery.textScalerOf(context).scale(16) / 16;
    // The words give up before the title, which needs more room too.
    final wordsWidth = math.max(
      _kWordsWidth,
      _kLargeWordsWidth + growth + _kTitleWidth * math.max(0, textScale - 1),
    );
    final iconsOnly = width - ringRoom < wordsWidth;
    final views = _Views.widthOf(percussion ? 4 : 3, iconsOnly: iconsOnly);
    final drive = _kDriveWidth + (iconsOnly ? CymbraMetrics.touch : waitWidth);
    final wanted = math.max(
      width / 2 - (percussion ? 220 : 192),
      iconsOnly ? _kDriveLeftBesideIcons : 0.0,
    );
    return _Places(
      iconsOnly: iconsOnly,
      driveLeft: math.max(
        0,
        math.min(wanted, width - views - ringRoom - 64 - drive - 8),
      ),
      scoreRoom: double.infinity,
      ring: ring,
    );
  }

  final bool iconsOnly;
  final double driveLeft;

  /// Beside the views, on a phone.
  final double scoreRoom;

  /// Whether the piece is one of today's session.
  final bool ring;
}

/// The bar of a phone. The score stands beside the views.
class _PhoneLine extends StatelessWidget {
  const _PhoneLine(this.places);

  final _Places places;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 54,
    child: Stack(
      children: [
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          // The way back and the gap beside it.
          width: math.max(52, places.driveLeft),
          child: const Row(
            children: [
              _Back(),
              SizedBox(width: 4),
              Expanded(child: _Lead()),
            ],
          ),
        ),
        Positioned(
          left: places.driveLeft,
          top: 0,
          bottom: 0,
          child: const _Drive(iconsOnly: true),
        ),
        Positioned(
          right: 0,
          top: 0,
          bottom: 0,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (places.ring) ...const [
                SessionRing(),
                SizedBox(width: Gaps.md),
              ],
              Padding(
                padding: const EdgeInsets.only(right: Gaps.md),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: isTextEnlarged(context)
                        ? places.scoreRoom
                        : double.infinity,
                  ),
                  child: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: _Score(LiveScoreSize.phone),
                  ),
                ),
              ),
              const CoachTarget(
                anchor: CoachAnchor.views,
                child: _Views(iconsOnly: true),
              ),
              const SizedBox(width: 2),
              const _Settings(),
            ],
          ),
        ),
      ],
    ),
  );
}

/// The bar of a tablet or a computer. The score follows the piece.
class _WideLine extends StatelessWidget {
  const _WideLine(this.places, {required this.score});

  final _Places places;
  final bool score;

  @override
  Widget build(BuildContext context) {
    final iconsOnly = places.iconsOnly;
    return SizedBox(
      height: 72,
      child: Stack(
        children: [
          Positioned(
            left: 12,
            top: 0,
            bottom: 0,
            // The way back and the gap beside it.
            width: math.max(58, places.driveLeft - 12),
            child: Row(
              children: [
                const _Back(),
                const SizedBox(width: 10),
                const Expanded(child: _Lead()),
                if (score)
                  Padding(
                    padding: iconsOnly
                        ? const EdgeInsets.only(left: 8, right: 12)
                        : const EdgeInsets.only(left: 12, right: 40),
                    child: _Score(
                      iconsOnly ? LiveScoreSize.phone : LiveScoreSize.bar,
                    ),
                  ),
              ],
            ),
          ),
          Positioned(
            left: places.driveLeft,
            top: 0,
            bottom: 0,
            child: _Drive(iconsOnly: iconsOnly),
          ),
          Positioned(
            right: 10,
            top: 0,
            bottom: 0,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (places.ring) ...const [
                  SessionRing(),
                  SizedBox(width: _kRingGap),
                ],
                CoachTarget(
                  anchor: CoachAnchor.views,
                  child: _Views(iconsOnly: iconsOnly),
                ),
                const SizedBox(width: 6),
                const _Settings(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Settings extends StatelessWidget {
  const _Settings();

  @override
  Widget build(BuildContext context) =>
      const CoachTarget(anchor: CoachAnchor.settings, child: _SettingsButton());
}

/// The bar on two lines, on a tablet too narrow to write the title on the line
/// of the buttons: the piece and its score above what drives it.
///
/// Drawings: `Refonte-lecteur-barre-petits-formats-*`,
/// `Refonte-lecteur-seance-petite-tablette-*`.
class _TwoLines extends StatelessWidget {
  const _TwoLines({
    required this.percussion,
    required this.score,
    required this.ring,
  });

  final bool percussion;
  final bool score;
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final wait = BarToggle.widthOf(
      context,
      AppLocalizations.of(context).playerWaitForMe,
    );
    final views = _Views.widthOf(percussion ? 4 : 3, iconsOnly: true);
    return Padding(
      padding: const EdgeInsets.only(left: 12, right: 10),
      child: Column(
        children: [
          SizedBox(
            height: 56,
            child: Row(
              children: [
                const _Back(),
                const SizedBox(width: 10),
                const Expanded(child: _Lead()),
                if (score)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: Gaps.md),
                    child: _Score(LiveScoreSize.bar),
                  ),
                if (ring) const SessionRing(),
                const _Settings(),
              ],
            ),
          ),
          SizedBox(
            height: 60,
            child: LayoutBuilder(
              builder: (context, box) => Row(
                children: [
                  _Drive(
                    iconsOnly:
                        _kDriveWidth + wait + Gaps.lg + views > box.maxWidth,
                  ),
                  const Spacer(),
                  const CoachTarget(
                    anchor: CoachAnchor.views,
                    child: _Views(iconsOnly: true),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Back extends StatelessWidget {
  const _Back();

  @override
  Widget build(BuildContext context) => IconButton(
    icon: const Icon(Icons.arrow_back),
    tooltip: AppLocalizations.of(context).backToLibrary,
    onPressed: () => Navigator.of(context).maybePop(),
  );
}

/// What drives the piece: back to the start, play, the speed and the waiting.
class _Drive extends ConsumerWidget {
  const _Drive({required this.iconsOnly});

  final bool iconsOnly;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final (playing, waitMode, lesson) = ref.watch(
      playerProvider.select(
        (d) => (d.isPlaying, d.waitMode, d.lessonContext != null),
      ),
    );
    final player = ref.read(playerProvider.notifier);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const _BackToStart(),
        SizedBox(width: compact ? 4 : 10),
        PlayPauseButton(
          key: const Key('play-pause'),
          playing: playing,
          label: playing ? l10n.playerPause : l10n.playerPlay,
          onTap: playing
              ? () => player.setPlaying(false)
              : player.startPlayback,
        ),
        SizedBox(width: compact ? 10 : 18),
        const _Speed(),
        SizedBox(width: compact ? 6 : 10),
        CoachTarget(
          anchor: CoachAnchor.waitMode,
          child: BarToggle(
            key: const Key('wait-mode'),
            icon: Icons.hourglass_top,
            label: l10n.playerWaitForMe,
            showLabel: !iconsOnly,
            value: waitMode,
            onTap: lesson ? null : player.toggleWaitMode,
          ),
        ),
      ],
    );
  }
}

/// The score of the bar. It grows less than the other texts: it is drawn large,
/// and leaps at each level.
class _Score extends StatelessWidget {
  const _Score(this.size);

  final LiveScoreSize size;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.3,
    child: LiveScore(size: size),
  );
}

/// The name of the piece and where the player is in it, or the way out of the
/// passage being repeated.
class _Lead extends ConsumerWidget {
  const _Lead();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final (selective, from, to) = ref.watch(
      playerProvider.select(
        (d) => (d.isSelectiveRun, d.practiceStartMeasure, d.practiceEndMeasure),
      ),
    );
    if (selective && from != null && to != null) return _Repeated(from, to);
    final documentTitle = ref.watch(playerProvider.select((d) => d.title));
    // A catalogue score keeps the name it was opened under, in the app's
    // language (change: localize-music-catalog-names); any other shows what is
    // engraved. A file without a title of its own took that of its entry, which
    // has a name in each language too.
    final entry = ref.watch(selectedScoreProvider);
    final title =
        entry != null &&
            ((entry.isCatalog && entry.titleIn(l10n.localeName).isNotEmpty) ||
                (documentTitle ?? '').isEmpty ||
                documentTitle == entry.title)
        ? entry.displayTitle(l10n)
        : documentTitle;
    final (measure, total) = ref.watch(
      playerProvider.select((d) => (_measure(d), d.practiceMeasureCount)),
    );
    final place = switch (measure) {
      _ when total == 0 => '',
      null => l10n.playerMeasures(total),
      _ => l10n.playerMeasureOf(measure + 1, total),
    };
    if (ref.watch(playerProvider.select((d) => d.lessonContext != null))) {
      final begun = total > 0 && measure != null;
      return PieceHeading(
        title: title ?? '—',
        about: l10n.playerLesson,
        // A phone has no room for the word "measure".
        detail: compact && begun
            ? l10n.playerLessonPlace(measure + 1, total)
            : place,
        shortDetail: begun ? l10n.playerMeasureOfShort(measure + 1, total) : '',
      );
    }
    final composer = entry?.displayComposer(l10n) ?? '';
    return PieceHeading(
      title: title ?? '—',
      about: compact ? '' : composer,
      detail: compact ? capitalized(place) : place,
      shortDetail: total == 0 || measure == null
          ? ''
          : l10n.playerMeasureOfShort(measure + 1, total),
    );
  }

  /// The written measure being played, or null while the piece has not begun.
  static int? _measure(PlayerData d) {
    final waits = !d.isPlaying && d.elapsedMs <= d.startMs;
    if (d.armed || waits || d.countdownMs > 0) return null;
    final here = d.measureAt(d.referenceMs);
    return here == null ? null : d.writtenMeasureAt(here.index);
  }
}

/// The way out of the passage being repeated, and its measures.
class _Repeated extends ConsumerWidget {
  const _Repeated(this.from, this.to);

  final int from;
  final int to;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          key: const Key('practice-loop'),
          spacing: Gaps.md,
          children: [
            DangerButton(
              key: const Key('practice-stop-loop'),
              label: l10n.practiceStopLoop,
              size: ButtonSize.small,
              onPressed: () {
                final player = ref.read(playerProvider.notifier);
                player.setPlaying(false);
                player.clearPracticeRange();
                player.arm();
              },
            ),
            // Bars read 1-based for the musician; the state is 0-based.
            Text(
              l10n.practiceBars(from + 1, to + 1),
              style: context.type.muted(
                context.metrics.compact ? TextSize.s12 : TextSize.s14,
                weight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Back to the first note. Held down, back by one measure.
class _BackToStart extends ConsumerWidget {
  const _BackToStart();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final canRewind = ref.watch(
      playerProvider.select((d) => d.measureStartMs.isNotEmpty),
    );
    final player = ref.read(playerProvider.notifier);
    // The tooltip must be manual: its own touch trigger is a long press, which
    // would win over this one. Hovering still shows it.
    return Tooltip(
      message: l10n.playerBackToStart,
      excludeFromSemantics: true,
      triggerMode: TooltipTriggerMode.manual,
      child: IconButton(
        key: const Key('back-to-start'),
        onPressed: player.restartFromTop,
        onLongPress: canRewind ? player.rewindOneMeasure : null,
        icon: Icon(Icons.skip_previous, semanticLabel: l10n.playerBackToStart),
      ),
    );
  }
}

/// The speed and its tempo, lit by each beat of the metronome.
class _Speed extends ConsumerStatefulWidget {
  const _Speed();

  @override
  ConsumerState<_Speed> createState() => _SpeedState();
}

class _SpeedState extends ConsumerState<_Speed>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
    value: 1,
  );
  double _strength = 1;

  @override
  void initState() {
    super.initState();
    ref.listenManual(playerProvider.select((d) => d.beatCount), (_, _) {
      final data = ref.read(playerProvider);
      if (!data.metronomeEnabled) return;
      // The first beat of a measure lights it twice as much.
      setState(() => _strength = data.lastBeatAccent ? 1 : .5);
      _pulse.forward(from: 0);
    });
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (speed, bpm, lesson) = ref.watch(
      playerProvider.select(
        (d) => (d.speed, d.playedBpm, d.lessonContext != null),
      ),
    );
    final player = ref.read(playerProvider.notifier);
    return SpeedStepper(
      key: const Key('speed'),
      speedText: l10n.playSpeedPercent((speed * 100).round()),
      bpm: bpm,
      bpmLabel: l10n.playSpeedBeats(bpm),
      slowerLabel: l10n.playerSlower,
      fasterLabel: l10n.playerFaster,
      onSlower: !lesson && speed > kMinSpeed
          ? () => player.setSpeed(speed - .25)
          : null,
      onFaster: !lesson && speed < kMaxSpeed
          ? () => player.setSpeed(speed + .25)
          : null,
      beat: _pulse.drive(Tween(begin: _strength, end: 0)),
    );
  }
}

class _Views extends ConsumerWidget {
  const _Views({required this.iconsOnly});

  final bool iconsOnly;

  static double widthOf(int count, {required bool iconsOnly}) =>
      8.0 + count * (iconsOnly ? 44 : 86);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final (mode, percussion) = ref.watch(
      playerProvider.select((d) => (d.mode, d.isPercussion)),
    );
    // The full score cannot be read on a phone; the stage is for drums only. A
    // mode chosen elsewhere falls back to what is drawn instead.
    final phone = context.metrics.compact;
    return ViewSwitch<RenderMode>(
      values: [
        if (percussion) RenderMode.stage,
        RenderMode.synthesia,
        RenderMode.staff,
        if (!phone) RenderMode.partition,
      ],
      selected: switch (mode) {
        RenderMode.partition when phone => RenderMode.staff,
        RenderMode.stage when !percussion => RenderMode.synthesia,
        _ => mode,
      },
      labelOf: (mode) => switch (mode) {
        RenderMode.stage => l10n.modeStage,
        RenderMode.synthesia => l10n.modeSynthesia,
        RenderMode.staff => l10n.modeStaff,
        RenderMode.partition => l10n.modePartition,
      },
      iconOf: (mode) => switch (mode) {
        RenderMode.stage => Icons.view_in_ar,
        RenderMode.synthesia => Icons.waterfall_chart,
        RenderMode.staff => Icons.music_note,
        RenderMode.partition => Icons.article,
      },
      iconsOnly: iconsOnly,
      onSelected: ref.read(playerProvider.notifier).setMode,
    );
  }
}

/// Opens the settings. Its dot says whether an instrument is there.
class _SettingsButton extends ConsumerWidget {
  const _SettingsButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final tokens = context.tokens;
    final connected =
        ref.watch(effectivePlayerInputSourceProvider) ==
            PlayerInputSource.microphone ||
        ref.watch(playerProvider.select((d) => d.midiConnected));
    return Semantics(
      value: connected ? l10n.midiConnected : l10n.midiStatusNone,
      child: Stack(
        children: [
          IconButton(
            icon: const Icon(Icons.tune),
            tooltip: l10n.settings,
            onPressed: () => openPlaySettings(context, ref),
          ),
          Positioned(
            left: context.metrics.compact ? 30 : 32,
            top: 9,
            child: IgnorePointer(
              child: StatusDot(
                key: const Key('instrument-dot'),
                color: connected ? tokens.success : tokens.leftHand,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
