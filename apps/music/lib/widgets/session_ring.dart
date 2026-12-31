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
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../components/practice_ring.dart';
import '../components/sign_bubble.dart';
import '../l10n/gen/app_localizations.dart';
import '../state/daily_session.dart';
import '../state/daily_session_core.dart';
import '../state/player_notifier.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import 'sheet_help_overlay.dart';

/// How long the piece of today's session was played, in the bar of the player
/// (change: add-music-daily-session). A long press says what it is.
///
/// A piece ticked while it is played shows a check, then an empty place: what
/// stands beside does not move.
class SessionRing extends ConsumerStatefulWidget {
  const SessionRing({super.key});

  /// How long the check stays.
  static const checkTime = Duration(seconds: 5);

  @override
  ConsumerState<SessionRing> createState() => _SessionRingState();
}

class _SessionRingState extends ConsumerState<SessionRing> {
  Timer? _check;
  bool _explained = false;

  @override
  void initState() {
    super.initState();
    ref.listenManual(piecePracticeProvider, (before, now) {
      if (before == null || before.done || now == null || !now.done) return;
      _check?.cancel();
      setState(() {
        _explained = false;
        _check = Timer(
          SessionRing.checkTime,
          () => setState(() => _check = null),
        );
      });
    });
  }

  @override
  void dispose() {
    _check?.cancel();
    super.dispose();
  }

  void _explain() {
    ref.read(playerProvider.notifier).setPlaying(false);
    setState(() => _explained = true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final practice = ref.watch(piecePracticeProvider);
    final Widget dial;
    if (practice == null || (practice.done && _check == null)) {
      dial = const SizedBox();
    } else if (practice.done) {
      dial = Semantics(
        key: const Key('session-check'),
        label: l10n.sessionRingDone,
        liveRegion: true,
        child: const Center(child: PracticeDial(value: 1)),
      );
    } else {
      dial = Semantics(
        key: const Key('session-ring'),
        label: l10n.homeSession,
        value: l10n.sessionRingLeft(minutesLeft(practice.played)),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onLongPress: _explain,
          child: Center(
            child: PracticeDial(value: shareOfPractice(practice.played)),
          ),
        ),
      );
    }
    return SizedBox.square(
      dimension: CymbraMetrics.touch,
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: dial,
          ),
          if (_explained && practice != null && !practice.done)
            _Explanation(
              left: l10n.sessionRingLeft(minutesLeft(practice.played)),
              onClose: () => setState(() => _explained = false),
            ),
        ],
      ),
    );
  }
}

class _Explanation extends StatelessWidget {
  const _Explanation({required this.left, required this.onClose});

  final String left;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => SheetHelpOverlay(
    builder: (context, ring) => LayoutBuilder(
      builder: (context, box) {
        final l10n = AppLocalizations.of(context);
        final compact = context.metrics.compact;
        final edges = MediaQuery.paddingOf(context);
        final side = compact ? 12.0 : 28.0;
        final width = math.min(
          PracticeBubble.widthOf(context),
          box.maxWidth - edges.horizontal - 2 * side,
        );
        final top = ring.center.dy + (compact ? 34 : 40);
        return Stack(
          fit: StackFit.expand,
          children: [
            // The first touch elsewhere only closes it.
            GestureDetector(
              key: const Key('session-bubble-outside'),
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: onClose,
            ),
            Positioned(
              left: ring.center.dx - 12,
              top: top - 11,
              child: HelpBubbleArrow(color: context.tokens.surface),
            ),
            Positioned(
              left: (ring.center.dx - width / 2).clamp(
                edges.left + side,
                box.maxWidth - edges.right - side - width,
              ),
              top: top,
              width: width,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: math.max(
                    0,
                    box.maxHeight - top - edges.bottom - 8,
                  ),
                ),
                child: PracticeBubble(
                  title: l10n.homeSession,
                  text: l10n.sessionRingText(enoughPractice.inMinutes),
                  left: left,
                  close: l10n.notationHelpClose,
                  onClose: onClose,
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}
