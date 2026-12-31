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
import '../components/cards.dart';
import '../components/opening_staff.dart';
import '../components/paper_actions.dart';
import '../components/piece_title.dart';
import '../components/practice_ring.dart';
import '../courses/course_manifest.dart';
import '../courses/lesson_opening.dart';
import '../l10n/gen/app_localizations.dart';
import '../services/course_catalog_service.dart';
import '../painters/celebration_motion.dart';
import '../state/daily_session.dart';
import '../state/daily_session_core.dart' show minutesLeft, shareOfPractice;
import '../state/lesson_piece.dart';
import '../state/practice_places.dart' show shownScore;
import '../state/recent_pieces.dart';
import '../state/streak_notifier.dart';
import '../state/today_ledger.dart';
import '../theme/app_theme.dart' show ButtonSize;
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'lesson_staff.dart';

/// Rank of a lesson in its unit, from 1, and the name of the unit.
typedef LessonRank = ({int number, String unit});

/// How much of a piece was played today, and how long is left.
typedef _Practice = ({double share, String left});

double _radiusOf(BuildContext context) => context.metrics.compact ? 16 : 24;

double _marginOf(BuildContext context) => context.metrics.compact ? 18 : 32;

EdgeInsets _paddingOf(BuildContext context, {double right = 0}) =>
    EdgeInsets.only(
      left: _marginOf(context),
      right: right,
      bottom: context.metrics.compact ? 16 : 30,
    );

/// Says what an activity of today's session is, and starts it.
///
/// Drawings: `Refonte-seance-*`.
class SessionPaper extends StatelessWidget {
  const SessionPaper({
    super.key,
    required this.activity,
    required this.rankOf,
    required this.onOpen,
  });

  final SessionActivity activity;
  final LessonRank Function(CourseListing lesson) rankOf;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => switch (activity) {
    PieceActivity(:final piece) => _PiecePaper(piece, onOpen: onOpen),
    LessonActivity(:final lesson) => _LessonPaper(
      lesson,
      rank: rankOf(lesson),
      review: false,
      onOpen: onOpen,
    ),
    ReviewActivity(:final lesson) => _LessonPaper(
      lesson,
      rank: rankOf(lesson),
      review: true,
      onOpen: onOpen,
    ),
  };
}

Widget _opening(BuildContext context, String? notes, {String? timeSignature}) =>
    OpeningStaff(
      openingNotes: notes,
      drums: false,
      timeSignature: timeSignature,
      space: context.metrics.compact ? 8.4 : 14,
      radius: 0,
      asPlayed: true,
    );

class _PiecePaper extends ConsumerWidget {
  const _PiecePaper(this.piece, {required this.onOpen});

  final PlayedPiece piece;
  final VoidCallback onOpen;

  String _eyebrow(
    AppLocalizations l10n, {
    required bool compact,
    required bool begun,
    required int left,
  }) {
    // A phone has no room for the text.
    if (compact) {
      return begun
          ? l10n.sessionPieceShortLeft(left)
          : l10n.sessionPieceShort(left);
    }
    final score = piece.best ?? piece.partBest?.score;
    return score == null
        ? l10n.sessionPiece
        : l10n.sessionPieceScore(shownScore(score));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final entry = piece.entry;
    final composer = entry.displayComposer(l10n);
    final played = ref.watch(
      todayLedgerProvider.select((s) => s.practiceOf(sessionPieceId(entry))),
    );
    final left = minutesLeft(played);
    final begun = played > Duration.zero;
    return _Paper(
      eyebrow: _eyebrow(l10n, compact: compact, begun: begun, left: left),
      title: unbroken(entry.displayTitle(l10n)),
      text: [
        if (composer.isNotEmpty) composer,
        if (!begun) l10n.sessionPieceText(left),
      ].join('\n'),
      practice: begun
          ? (
              share: shareOfPractice(played),
              left: l10n.sessionPieceTextLeft(left),
            )
          : null,
      action: piece.onlyChosen ? l10n.homeBegin : l10n.homeResume,
      onAction: onOpen,
      picture: _opening(
        context,
        entry.openingNotes,
        timeSignature: entry.timeSig,
      ),
    );
  }
}

class _LessonPaper extends ConsumerWidget {
  const _LessonPaper(
    this.lesson, {
    required this.rank,
    required this.review,
    required this.onOpen,
  });

  final CourseListing lesson;
  final LessonRank rank;

  /// Whether one exercise of it is done again.
  final bool review;
  final VoidCallback onOpen;

  /// Two measures are enough to recognise a piece.
  static String? _start(String? opening) =>
      opening?.split(' | ').take(2).join(' | ');

  String _eyebrow(AppLocalizations l10n, {required bool compact}) =>
      switch ((review, compact)) {
        (true, true) => l10n.sessionReview,
        (true, false) => l10n.sessionReviewUnit(rank.unit),
        (false, true) => l10n.sessionLessonNumber(rank.number),
        (false, false) => l10n.pathLessonOf(rank.number, rank.unit),
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final compact = context.metrics.compact;
    final lang = Localizations.localeOf(context).languageCode;
    // The summary and the notes come with the lesson; the paper is complete
    // without them.
    final manifest = ref.watch(courseManifestProvider(lesson.id)).valueOrNull;
    final staff = lessonOpening(manifest?.blocks ?? const []);
    final piece = manifest?.blocks.whereType<PieceBlock>().firstOrNull;
    final entry = piece == null
        ? null
        : ref.watch(lessonStepPieceProvider(piece.score)).valueOrNull;
    return _Paper(
      eyebrow: _eyebrow(l10n, compact: compact),
      title: resolveInline(piece?.title ?? lesson.title, lang),
      text: review
          ? l10n.sessionReviewText
          : resolveInline(manifest?.summary ?? const {}, lang),
      action: review ? l10n.sessionReviewStart : l10n.pathStart,
      onAction: onOpen,
      picture: piece != null
          ? _opening(context, _start(piece.opening ?? entry?.openingNotes))
          : staff == null
          ? null
          : ExcludeSemantics(
              child: LessonStaff(
                clef: staff.clef,
                keyFifths: staff.keyFifths,
                time: staff.time,
                elements: staff.elements,
                scale: LessonStaffScale.session,
                onBeats: true,
              ),
            ),
    );
  }
}

class _Paper extends StatelessWidget {
  const _Paper({
    required this.eyebrow,
    required this.title,
    required this.text,
    required this.action,
    required this.onAction,
    required this.picture,
    this.practice,
  });

  final String eyebrow;
  final String title;

  /// Left out on a phone, which has no room for it.
  final String text;
  final String action;
  final VoidCallback onAction;
  final Widget? picture;

  /// How much of a piece already begun today was played, and how long is left.
  /// A phone says it in [eyebrow].
  final _Practice? practice;

  @override
  Widget build(BuildContext context) => PaperSurface(
    radius: _radiusOf(context),
    child: Builder(
      builder: (context) {
        final compact = context.metrics.compact;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Padding(
                padding: _paddingOf(
                  context,
                ).copyWith(top: compact ? 18 : 35, right: compact ? 10 : 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Heading(
                      eyebrow: eyebrow,
                      title: title,
                      practice: practice,
                    ),
                    Expanded(
                      child: compact
                          ? const SizedBox()
                          : _Explanation(text, practice: practice),
                    ),
                    ButtonScale(
                      size: compact ? ButtonSize.medium : ButtonSize.large,
                      child: FilledButton.icon(
                        key: const Key('path-start'),
                        onPressed: onAction,
                        icon: const Icon(Icons.play_arrow),
                        label: Text(action),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (picture case final picture?)
              Padding(
                padding: EdgeInsets.symmetric(vertical: compact ? 6 : 18),
                child: SizedBox(
                  width: context.byFormat(
                    phone: 180,
                    tablet: 290,
                    desktop: 300,
                  ),
                  child: picture,
                ),
              ),
            SizedBox(width: compact ? 12 : 28),
          ],
        );
      },
    ),
  );
}

/// What kind of activity it is, over its title.
class _Heading extends StatelessWidget {
  const _Heading({
    required this.eyebrow,
    required this.title,
    required this.practice,
  });

  final String eyebrow;
  final String title;
  final _Practice? practice;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          spacing: 6,
          children: [
            if (practice case final practice? when compact)
              PracticeRing(value: practice.share),
            Flexible(
              child: Text(
                eyebrow,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.muted(
                  compact ? TextSize.s12 : TextSize.s15,
                  weight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: compact ? 2 : 7),
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: context.type
              .title(
                compact ? TitleSize.s22 : TitleSize.s34,
                weight: FontWeight.w800,
              )
              .copyWith(height: compact ? 26 / 22 : 38 / 34),
        ),
      ],
    );
  }
}

/// As many whole lines as the height left has.
class _Explanation extends StatelessWidget {
  const _Explanation(this.text, {this.practice});

  final String text;
  final _Practice? practice;

  static const _line = 25.0;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 14),
    child: LayoutBuilder(
      builder: (context, box) {
        final line = MediaQuery.textScalerOf(context).scale(_line);
        final lines = box.maxHeight ~/ line;
        if (lines == 0) return const SizedBox();
        final style = context.type.muted(TextSize.s17, height: _line / 17);
        final practice = this.practice;
        // The line of the ring goes first when there is room for one only.
        final above = practice == null ? lines : lines - 1;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (text.isNotEmpty && above > 0)
              Text(
                text,
                maxLines: above,
                overflow: TextOverflow.ellipsis,
                style: style,
              ),
            if (practice != null)
              Row(
                spacing: 9,
                children: [
                  PracticeRing(value: practice.share),
                  Flexible(
                    child: Text(
                      practice.left,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: style,
                    ),
                  ),
                ],
              ),
          ],
        );
      },
    ),
  );
}

/// The goal of the day is reached: the days in a row, and what is left for who
/// wants more.
///
/// Drawings: `Refonte-seance-faite-*`.
class SessionDonePaper extends ConsumerWidget {
  const SessionDonePaper({
    super.key,
    required this.left,
    required this.onOpen,
    this.motion,
  });

  /// The activities still proposed.
  final List<SessionActivity> left;
  final ValueChanged<SessionActivity> onOpen;

  /// While the goal just reached is celebrated: its check lands with the ring.
  final GoalMotion? motion;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final streak = ref.watch(streakProvider).valueOrNull?.current ?? 0;
    final next = left.firstOrNull;
    final text = [
      if (streak > 0) l10n.sessionStreak(streak),
      if (next == null)
        l10n.sessionTomorrow
      else
        l10n.sessionLeft(
          left.length > 1
              ? 'other'
              : switch (next) {
                  LessonActivity() => 'lesson',
                  PieceActivity() => 'piece',
                  ReviewActivity() => 'review',
                },
          left.length,
        ),
    ].join(' ');
    return PaperSurface(
      radius: _radiusOf(context),
      child: Builder(
        builder: (context) {
          final compact = context.metrics.compact;
          return Padding(
            padding: _paddingOf(
              context,
              right: _marginOf(context),
            ).copyWith(top: compact ? 15 : 30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  spacing: compact ? 10 : 15,
                  children: [
                    Transform.scale(
                      scale: motion?.checkScale ?? 1,
                      child: Icon(
                        Icons.check_circle,
                        size: compact ? 24 : 36,
                        color: context.tokens.success,
                      ),
                    ),
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          l10n.sessionDone,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: context.type.title(
                            compact ? TitleSize.s22 : TitleSize.s34,
                            weight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: compact ? 6 : 14),
                Expanded(
                  child: Text(
                    text,
                    style: context.type.muted(
                      compact ? TextSize.s14 : TextSize.s19,
                      height: compact ? 20 / 14 : 28 / 19,
                    ),
                  ),
                ),
                if (next != null)
                  ButtonScale(
                    size: compact ? ButtonSize.medium : ButtonSize.large,
                    child: SoftButton(
                      key: const Key('session-more'),
                      label: switch (next) {
                        LessonActivity() => l10n.pathStart,
                        PieceActivity(piece: PlayedPiece(onlyChosen: true)) =>
                          l10n.homeBegin,
                        PieceActivity() => l10n.homeResume,
                        ReviewActivity() => l10n.sessionReviewStart,
                      },
                      icon: Icons.play_arrow,
                      onPressed: () => onOpen(next),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
