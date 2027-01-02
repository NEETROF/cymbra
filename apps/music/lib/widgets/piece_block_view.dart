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

import '../components/buttons.dart';
import '../components/opening_staff.dart';
import '../components/paper_actions.dart';
import '../components/panel.dart' show WideButton;
import '../courses/course_manifest.dart';
import '../l10n/gen/app_localizations.dart';
import '../screens/open_score.dart';
import '../state/course_completion_notifier.dart';
import '../state/lesson_context.dart';
import '../state/lesson_piece.dart';
import '../state/player_data.dart';
import '../state/practice_places.dart' show shownScore;
import '../state/score_catalog.dart';
import '../theme/app_theme.dart' show ButtonSize;
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'lesson_frame.dart';

/// A real piece to play in a lesson: what is asked, its first notes, its goal, and
/// the way to the player. Once it was played, its best score (change:
/// add-music-piece-lessons).
///
/// Drawings: `Refonte-lecon-morceau-avant-*`, `Refonte-lecon-morceau-deja-*`.
class PieceBlockView extends ConsumerStatefulWidget {
  const PieceBlockView({
    super.key,
    required this.courseId,
    required this.stepIndex,
    required this.block,
    required this.onPlayed,
  });

  final String courseId;
  final int stepIndex;
  final PieceBlock block;

  /// Called after a run, or when the piece cannot be opened: the lesson may go on.
  final void Function({required bool flawless}) onPlayed;

  @override
  ConsumerState<PieceBlockView> createState() => _PieceBlockViewState();
}

class _PieceBlockViewState extends ConsumerState<PieceBlockView> {
  bool _open = false;

  /// Why the piece did not open, last time.
  PieceOpenOutcome? _trouble;

  PieceBlock get _block => widget.block;

  LessonContext _lesson() => LessonContext(
    hands: switch (_block.hands) {
      LessonHands.right => Hand.right,
      LessonHands.left => Hand.left,
      LessonHands.both => Hand.both,
    },
    speed: _block.speed,
    waitMode: _block.waitMode,
    metronome: _block.metronome,
    readingAid: _block.readingAid == LessonReadingAid.off
        ? NoteReadingAid.off
        : NoteReadingAid.name,
    passPct: _block.passPct,
    firstPiece: ref.read(courseCompletionProvider).passed.isEmpty,
    onResult: (result) {
      final passed = shownScore(result.overallSyncPct) >= _block.passPct;
      ref
          .read(courseCompletionProvider.notifier)
          .recordPieceResult(
            widget.courseId,
            stepIndex: widget.stepIndex,
            passed: passed,
            syncPct: result.overallSyncPct,
          );
      if (mounted) widget.onPlayed(flawless: passed);
    },
  );

  Future<void> _play(CatalogEntry? entry) async {
    if (_open) return;
    _open = true;
    final outcome = entry == null
        ? PieceOpenOutcome.missing
        : await openScoreForLesson(context, ref, entry, lesson: _lesson());
    _open = false;
    if (!mounted) return;
    setState(
      () => _trouble = outcome == PieceOpenOutcome.opened ? null : outcome,
    );
    if (_trouble != null) widget.onPlayed(flawless: false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final compact = context.metrics.compact;
    final piece = ref.watch(lessonStepPieceProvider(_block.score));
    final entry = piece.valueOrNull;
    final best = ref.watch(
      courseCompletionProvider.select(
        (s) => s.stepBest[pieceStepKey(widget.courseId, widget.stepIndex)],
      ),
    );
    final score = best == null ? null : shownScore(best);
    final passed = score != null && score >= _block.passPct;
    final play = piece.isLoading ? null : () => _play(entry);
    return LessonFrame(
      bodyLeast: compact ? 250 : 500,
      body: _PieceToPlay(
        title: resolveInline(_block.title, lang),
        text: switch (_trouble) {
          PieceOpenOutcome.missing => l10n.pieceStepMissing,
          PieceOpenOutcome.offline => l10n.pieceStepOffline,
          _ when passed => l10n.pieceStepAgain,
          _ => resolveInline(_block.prompt, lang),
        },
        openingNotes: _block.opening ?? entry?.openingNotes,
        goal: passed ? null : l10n.pieceStepGoal(_block.passPct),
        passed: passed ? l10n.pieceStepPassed(score) : null,
      ),
      footer: ButtonScale(
        size: compact ? ButtonSize.medium : ButtonSize.large,
        child: score == null
            ? WideButton(
                width: compact ? 150 : 220,
                child: FilledButton.icon(
                  key: const Key('piece-play'),
                  onPressed: play,
                  icon: const Icon(Icons.play_arrow),
                  label: Text(l10n.pieceStepPlay),
                ),
              )
            : WideButton(
                width: compact ? 140 : 190,
                child: SoftButton(
                  key: const Key('piece-play'),
                  onPressed: play,
                  icon: Icons.replay_rounded,
                  label: l10n.summaryReplayShort,
                ),
              ),
      ),
    );
  }
}

/// The words, the first notes and the goal, on the paper of the lesson.
class _PieceToPlay extends StatelessWidget {
  const _PieceToPlay({
    required this.title,
    required this.text,
    required this.openingNotes,
    required this.goal,
    required this.passed,
  });

  final String title;
  final String text;
  final String? openingNotes;

  /// Exactly one of them is said.
  final String? goal;
  final String? passed;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final tokens = context.tokens;
    final passed = this.passed;
    final align = compact ? TextAlign.start : TextAlign.center;
    final staff = OpeningStaff(
      openingNotes: openingNotes,
      drums: false,
      space: compact ? 11 : 22,
      radius: 0,
      asPlayed: true,
    );
    return Column(
      crossAxisAlignment: compact
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        SizedBox(height: compact ? 5 : 18),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 30),
          child: Semantics(
            header: true,
            child: Text(
              title,
              maxLines: compact ? 1 : 2,
              overflow: TextOverflow.ellipsis,
              textAlign: align,
              style: context.type.title(
                compact ? TitleSize.s27 : TitleSize.s58,
                weight: FontWeight.w800,
                height: 1.1,
              ),
            ),
          ),
        ),
        SizedBox(height: compact ? 6 : 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 30),
          child: Semantics(
            liveRegion: true,
            child: Text(
              text,
              textAlign: align,
              style: context.type.muted(
                compact ? TextSize.s15 : TextSize.s24,
                weight: FontWeight.w500,
              ),
            ),
          ),
        ),
        SizedBox(height: compact ? 6 : 16),
        Expanded(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              compact ? 16 : 30,
              0,
              compact ? 16 : 30,
              compact ? 22 : 38,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1080),
              child: staff,
            ),
          ),
        ),
        SizedBox(height: compact ? 4 : 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 30),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: compact ? 8 : (passed == null ? 12 : 14),
            children: [
              Icon(
                passed == null ? Icons.flag_outlined : Icons.check_circle,
                size: passed == null
                    ? (compact ? 20 : 30)
                    : (compact ? 24 : 40),
                color: passed == null ? tokens.accent : tokens.success,
              ),
              Flexible(
                child: Text(
                  passed ?? goal ?? '',
                  style: passed == null
                      ? context.type.text(
                          compact ? TextSize.s16 : TextSize.s24,
                          weight: FontWeight.w600,
                        )
                      : context.type.title(
                          compact ? TitleSize.s20 : TitleSize.s34,
                          weight: FontWeight.w700,
                          color: tokens.success,
                        ),
                ),
              ),
            ],
          ),
        ),
        // Clear of the buttons.
        SizedBox(height: compact ? 100 : 180),
      ],
    );
  }
}
