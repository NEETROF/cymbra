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

import '../l10n/gen/app_localizations.dart';
import '../state/performance_scoring.dart';
import '../state/player_notifier.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';

/// Where the score stands: large over the cascade, under the staff of the
/// drums, or in the bar of the player.
enum LiveScoreSize { surface, staff, bar, phone }

/// The share of right notes while playing, and how many in a row. Absent when
/// the run is not scored.
///
/// It leaps, with a small burst, each time it reaches a higher level
/// (`gamified-feedback`).
///
/// Drawings: `Refonte-lecteur-*`, `Refonte-batterie-*`.
class LiveScore extends ConsumerStatefulWidget {
  const LiveScore({super.key, required this.size});

  final LiveScoreSize size;

  /// How far the line under the figure is drawn above its place.
  static const double captionLift = 6;

  @override
  ConsumerState<LiveScore> createState() => _LiveScoreState();
}

class _LiveScoreState extends ConsumerState<LiveScore>
    with SingleTickerProviderStateMixin {
  // Eager: the widget stays mounted while no run is active, and a controller
  // first touched by dispose() would look its ticker up too late.
  late final AnimationController _leap;

  @override
  void initState() {
    super.initState();
    _leap = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    // On the way up only: losing a level stays quiet.
    ref.listenManual(
      performanceScorerProvider.select((s) => s.active ? s.tier : 0),
      (before, now) {
        if (now > (before ?? 0)) _leap.forward(from: 0);
      },
    );
  }

  @override
  void dispose() {
    _leap.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (active, percent, streak) = ref.watch(
      performanceScorerProvider.select(
        (s) => (s.active, s.syncPercent.round(), s.combo),
      ),
    );
    // Nothing is judged before the first note.
    final counting = ref.watch(playerProvider.select((d) => d.countdownMs > 0));
    if (!active || counting) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final percussion = ref.watch(playerProvider.select((d) => d.isPercussion));
    final figure = Text(
      l10n.playSpeedPercent(percent),
      maxLines: 1,
      style: context.type
          .title(
            switch (widget.size) {
              LiveScoreSize.surface => TitleSize.s56,
              LiveScoreSize.staff => TitleSize.s46,
              LiveScoreSize.bar => TitleSize.s28,
              LiveScoreSize.phone => TitleSize.s18,
            },
            weight: widget.size == LiveScoreSize.phone
                ? FontWeight.w700
                : FontWeight.w800,
          )
          .copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
    );
    final caption = switch ((percussion, streak)) {
      (false, < 2) => l10n.liveScoreNotes,
      (false, _) => l10n.liveScoreNotesStreak(streak),
      (true, < 2) => l10n.liveScoreHits,
      (true, _) => l10n.liveScoreHitsStreak(streak),
    };
    return IgnorePointer(
      child: Semantics(
        label: l10n.scoringGaugeLabel(percent),
        excludeSemantics: true,
        child: AnimatedBuilder(
          animation: _leap,
          builder: (context, child) => Transform.scale(
            alignment: Alignment.centerLeft,
            scale: 1 + .12 * math.sin(math.pi * _leap.value),
            child: CustomPaint(
              foregroundPainter: _BurstPainter(
                _leap.value,
                context.tokens.accent,
              ),
              child: child,
            ),
          ),
          child: switch (widget.size) {
            LiveScoreSize.bar || LiveScoreSize.phone => figure,
            _ => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                figure,
                Transform.translate(
                  offset: const Offset(2, -LiveScore.captionLift),
                  child: Text(
                    caption,
                    maxLines: 1,
                    style: context.type.muted(
                      TextSize.s15,
                      weight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          },
        ),
      ),
    );
  }
}

/// Sparks leaving the figure as [progress] goes from 0 to 1. Nothing at either
/// end.
class _BurstPainter extends CustomPainter {
  const _BurstPainter(this.progress, this.color);

  final double progress;
  final Color color;

  static const _count = 12;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || progress >= 1) return;
    final left = 1 - progress;
    final reach = (1 - left * left) * size.shortestSide * .8;
    final paint = Paint()..color = color.withValues(alpha: left);
    for (var i = 0; i < _count; i++) {
      canvas.drawCircle(
        size.center(Offset.zero) +
            Offset.fromDirection(2 * math.pi * i / _count + i * .3, reach),
        left * 2.5 + .8,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) =>
      old.progress != progress || old.color != color;
}
