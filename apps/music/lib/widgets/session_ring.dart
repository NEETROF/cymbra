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
/// (change: add-music-daily-session), then a check for the rest of the day. A long
/// press says what it is.
class SessionRing extends ConsumerStatefulWidget {
  const SessionRing({super.key});

  @override
  ConsumerState<SessionRing> createState() => _SessionRingState();
}

class _SessionRingState extends ConsumerState<SessionRing> {
  bool _explained = false;

  void _explain() {
    ref.read(playerProvider.notifier).setPlaying(false);
    setState(() => _explained = true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final practice = ref.watch(piecePracticeProvider);
    if (practice == null) return const SizedBox.square(dimension: _size);
    final (:played, :done) = practice;
    return SizedBox.square(
      dimension: _size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: Semantics(
              key: Key(done ? 'session-check' : 'session-ring'),
              label: done ? l10n.sessionRingDone : l10n.homeSession,
              value: done ? null : l10n.sessionRingLeft(minutesLeft(played)),
              liveRegion: done,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onLongPress: _explain,
                child: Center(
                  child: PracticeDial(
                    value: done ? 1 : shareOfPractice(played),
                  ),
                ),
              ),
            ),
          ),
          if (_explained)
            _Explanation(
              played: played,
              done: done,
              onClose: () => setState(() => _explained = false),
            ),
        ],
      ),
    );
  }

  static const _size = CymbraMetrics.touch;
}

class _Explanation extends StatelessWidget {
  const _Explanation({
    required this.played,
    required this.done,
    required this.onClose,
  });

  final Duration played;
  final bool done;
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
                  text: done
                      ? l10n.sessionRingDoneText
                      : l10n.sessionRingText(enoughPractice.inMinutes),
                  state: done
                      ? l10n.sessionRingDoneShort
                      : l10n.sessionRingLeft(minutesLeft(played)),
                  done: done,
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
