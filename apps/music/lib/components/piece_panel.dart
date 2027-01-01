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

import '../layout/device_class.dart';
import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'buttons.dart';
import 'opening_staff.dart';
import 'piece_title.dart';
import 'way_scores.dart';

/// The panel at the right of a list: a part that scrolls, and actions that stay.
///
/// Drawings: `Refonte-catalogue-*`.
class ColumnPanel extends StatelessWidget {
  const ColumnPanel({
    super.key,
    required this.body,
    this.footer,
    this.scrolls = true,
  });

  final Widget body;
  final Widget? footer;

  /// Whether the panel makes [body] scroll; else it does so itself.
  final bool scrolls;

  @override
  Widget build(BuildContext context) => Material(
    color: context.tokens.surface,
    borderRadius: BorderRadius.circular(context.metrics.compact ? 16 : 24),
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: scrolls ? SingleChildScrollView(child: body) : body),
        ?footer,
      ],
    ),
  );
}

/// Something known about a piece.
typedef PieceFact = ({String label, String value});

/// A piece in detail: its first notes, what is known about it, what one can do.
///
/// Drawings: `Refonte-catalogue-*`, `Refonte-batterie-catalogue-*`,
/// `Refonte-catalogue-mes-*`, `Refonte-collection-*`; under the list,
/// `Refonte-partitions-debout-*`.
class PiecePanel extends StatelessWidget {
  const PiecePanel({
    super.key,
    required this.openingNotes,
    required this.drums,
    required this.title,
    required this.subtitle,
    required this.facts,
    required this.main,
    this.timeSignature,
    this.score,
    this.notes = const [],
    this.apart,
    this.corner,
    this.secondary,
    this.links = const [],
    this.sideBySide = false,
  });

  final String? openingNotes;
  final bool drums;
  final String? timeSignature;
  final String title;
  final String subtitle;
  final List<PieceFact> facts;

  /// A [PanelScore] or [PanelWays] that takes the place of the facts once the piece was played.
  final Widget? score;

  /// Sentences that stand for the facts where they have no room. The first one
  /// is the stronger.
  final List<String> notes;

  /// An action about what is said of the piece, below it. On a phone it takes
  /// the place of the facts, and comes before the [notes].
  final Widget? apart;

  /// At the end of the title, such as the heart.
  final Widget? corner;
  final Widget main;
  final Widget? secondary;

  /// The quieter actions, at both ends of a line.
  final List<Widget> links;

  /// On a phone, the two buttons on one line, rather than one above the other.
  final bool sideBySide;

  @override
  Widget build(BuildContext context) {
    if (context.isUpright) return _under(context);
    final compact = context.metrics.compact;
    final margin = compact ? 14.0 : 24.0;
    final edge = compact ? 8.0 : 12.0;
    final paper = context.byFormat<double>(
      phone: 88,
      tablet: 178,
      // The scores of each hand need the room.
      desktop: score is PanelWays ? 120 : 150,
    );
    final right = margin - (corner == null ? 0 : _aroundIcon);
    return ColumnPanel(
      body: Padding(
        padding: EdgeInsets.only(top: edge, bottom: compact ? 0 : edge),
        child: LayoutBuilder(
          builder: (context, box) {
            final long = PieceTitle.isLong(
              context,
              title,
              _longSize(compact),
              box.maxWidth -
                  margin -
                  right -
                  (corner == null ? 0 : CymbraMetrics.touch),
              weight: FontWeight.w800,
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  height: paper - (long && !compact ? longTitleRoom : 0),
                  margin: EdgeInsets.symmetric(horizontal: edge),
                  child: OpeningStaff(
                    openingNotes: openingNotes,
                    drums: drums,
                    timeSignature: timeSignature,
                    title: title,
                    space: compact ? 6 : 10,
                    radius: compact ? 12 : 16,
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    margin,
                    compact ? (long ? 7 : 11) : (long ? 18 : 22),
                    // The icon ends where the words under it do, and what answers
                    // to the finger goes on around it.
                    right,
                    switch (score) {
                      PanelWays() => compact ? 0 : 16,
                      _ => compact ? 3 : 20,
                    },
                  ),
                  child: _titleLine(context),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: margin),
                  child: _said(context),
                ),
              ],
            );
          },
        ),
      ),
      footer: Padding(
        padding: EdgeInsets.fromLTRB(
          margin,
          0,
          margin,
          context.byFormat(phone: 14, tablet: 22, desktop: 8),
        ),
        child: _actions(context),
      ),
    );
  }

  /// The same, lower and over the whole width, for the foot of a page. It is as
  /// high as what it says.
  Widget _under(BuildContext context) {
    final beside = apart ?? _firstFact(context);
    return Material(
      color: context.tokens.surface,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 24 - _aroundIcon, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 20,
                children: [
                  SizedBox(
                    width: 206,
                    height: _pictureHeight,
                    child: OpeningStaff(
                      openingNotes: openingNotes,
                      drums: drums,
                      timeSignature: timeSignature,
                      title: title,
                      space: 8.4,
                      radius: 16,
                    ),
                  ),
                  Expanded(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: _pictureHeight,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: Gaps.sm),
                            child: _titleLine(context),
                          ),
                          ?beside,
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  score ?? _Facts(facts: facts.skip(1).toList()),
                  const SizedBox(height: Gaps.lg),
                  Row(
                    spacing: 10,
                    children: [
                      if (secondary case final secondary?)
                        ConstrainedBox(
                          constraints: const BoxConstraints(
                            minWidth: 190,
                            minHeight: 48,
                          ),
                          child: ButtonScale(
                            size: ButtonSize.small,
                            child: secondary,
                          ),
                        ),
                      Expanded(
                        child: ButtonScale(
                          size: ButtonSize.medium,
                          child: main,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: Gaps.xs),
                  _wholeLine(links, around: true),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static const double _pictureHeight = 136;

  Widget? _firstFact(BuildContext context) => switch (facts.firstOrNull) {
    final fact? => _ShortFact(fact),
    null => null,
  };

  static TitleSize _titleSize(bool compact) =>
      compact ? TitleSize.s19 : TitleSize.s30;

  static TitleSize _longSize(bool compact) =>
      compact ? TitleSize.s18 : TitleSize.s26;

  /// What the staff of a large panel leaves to a title on two lines.
  static const double longTitleRoom = 24;

  /// Between an icon and the edge of its button.
  static const double _aroundIcon = (CymbraMetrics.touch - 24) / 2;

  /// What is said of the piece, under its title.
  Widget _said(BuildContext context) {
    final compact = context.metrics.compact;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (compact) ?_apart,
        ?score,
        if (notes.isNotEmpty)
          _notes(context)
        else if (score == null && (!compact || apart == null))
          _Facts(facts: facts),
        if (!compact) ?_apart,
      ],
    );
  }

  Widget? get _apart => switch (apart) {
    final action? => Align(
      alignment: AlignmentDirectional.centerStart,
      child: action,
    ),
    null => null,
  };

  Widget _titleLine(BuildContext context) {
    final compact = context.metrics.compact;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PieceTitle(
                title,
                size: context.isUpright ? TitleSize.s28 : _titleSize(compact),
                longSize: context.isUpright
                    ? TitleSize.s24
                    : _longSize(compact),
                weight: FontWeight.w800,
                height: 1.2,
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.muted(
                  compact
                      ? TextSize.s13
                      : (context.isUpright ? TextSize.s16 : TextSize.s17),
                ),
              ),
            ],
          ),
        ),
        ?corner,
      ],
    );
  }

  Widget _notes(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (index, note) in notes.indexed)
        Text(
          note,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: index == 0
              ? context.type.text(TextSize.s14, weight: FontWeight.w600)
              : context.type.muted(TextSize.s13),
        ),
    ],
  );

  Widget _actions(BuildContext context) {
    final compact = context.metrics.compact;
    final linkLine = links.isEmpty
        ? null
        : links.length < 3
        ? Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [for (final link in links) Flexible(child: link)],
          )
        : _wholeLine(links);
    final play = ButtonScale(size: ButtonSize.large, child: main);
    final other = secondary == null
        ? null
        : ButtonScale(size: ButtonSize.small, child: secondary!);
    if (!compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (other != null) ...[
            SizedBox(height: 48, child: other),
            const SizedBox(height: 10),
          ],
          play,
          const SizedBox(height: 10),
          linkLine ?? const SizedBox(height: CymbraMetrics.touch),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Gaps.sm,
      children: [
        ?linkLine,
        if (sideBySide)
          Row(
            spacing: 10,
            children: [
              if (other != null)
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 126),
                  child: other,
                ),
              Expanded(
                child: ButtonScale(size: ButtonSize.small, child: main),
              ),
            ],
          )
        else ...[
          play,
          ?other,
        ],
      ],
    );
  }
}

/// [children] over the whole width. They are longer than the line in some
/// languages: they are written smaller then, never cut.
Widget _wholeLine(List<Widget> children, {bool around = false}) =>
    LayoutBuilder(
      builder: (context, box) => FittedBox(
        fit: BoxFit.scaleDown,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: box.maxWidth),
          child: Row(
            mainAxisAlignment: around
                ? MainAxisAlignment.spaceAround
                : MainAxisAlignment.spaceBetween,
            spacing: Gaps.sm,
            children: children,
          ),
        ),
      ),
    );

/// A fact in a short column, its name above.
class _ShortFact extends StatelessWidget {
  const _ShortFact(this.fact);

  final PieceFact fact;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            fact.label,
            style: context.type.muted(compact ? TextSize.s12 : TextSize.s13),
          ),
          Text(
            fact.value,
            style: context.type.text(
              compact ? TextSize.s14 : TextSize.s15,
              weight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Lines on a large screen, short columns on a phone and at the foot of a page.
class _Facts extends StatelessWidget {
  const _Facts({required this.facts});

  final List<PieceFact> facts;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    if (context.metrics.compact || context.isUpright) {
      return Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: Gaps.md,
        runSpacing: context.metrics.compact ? 0 : Gaps.sm,
        children: [for (final fact in facts) _ShortFact(fact)],
      );
    }
    return Column(
      children: [
        for (final (index, (:label, :value)) in facts.indexed) ...[
          if (index > 0) const Divider(),
          MergeSemantics(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 39),
              child: Row(
                spacing: Gaps.md,
                children: [
                  Text(label, style: type.muted(TextSize.s15)),
                  Expanded(
                    child: Text(
                      value,
                      textAlign: TextAlign.end,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: type.text(
                        TextSize.s15,
                        weight: FontWeight.w600,
                        height: 1.2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// A quiet action in words, with its icon.
///
/// Drawings: `Refonte-catalogue-*` ("Classement", "Signaler"),
/// `Refonte-collection-*` ("Enlever de…", which [stands] out).
class QuietLink extends StatelessWidget {
  const QuietLink({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.stands = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  /// In the ink of the text, where the action is on its own.
  final bool stands;

  @override
  Widget build(BuildContext context) {
    final ink = stands
        ? Theme.of(context).colorScheme.onSurface
        : context.tokens.mutedText;
    return TextButton.icon(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: ink,
        iconColor: ink,
        padding: EdgeInsets.zero,
        minimumSize: const Size.square(CymbraMetrics.touch),
        textStyle: context.type.text(TextSize.s14, weight: FontWeight.w600),
      ),
      icon: Icon(icon, size: 20),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }
}

/// The best score of a piece, in its panel: with [bar] on a phone or while no try
/// is known, else with [curve].
///
/// Drawings: `Refonte-catalogue-scores-*`.
class PanelScore extends StatelessWidget {
  const PanelScore({
    super.key,
    required this.score,
    required this.title,
    required this.text,
    required this.bar,
    this.curve,
  });

  final String score;

  /// What [score] is.
  final String title;

  /// How many tries it took; null when unknown. A phone has no room for it.
  final String? text;
  final Widget bar;
  final Widget? curve;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final type = context.type;
    final barShown = compact || curve == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          spacing: compact ? 10 : 14,
          children: [
            Text(
              score,
              style: type.title(compact ? TitleSize.s26 : TitleSize.s40),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    title,
                    style: type.text(
                      compact ? TextSize.s13 : TextSize.s15,
                      weight: FontWeight.w600,
                    ),
                  ),
                  if (text case final text? when !compact)
                    Text(text, style: type.muted(TextSize.s14)),
                  if (barShown)
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: compact ? 6 : 8),
                      child: bar,
                    ),
                ],
              ),
            ),
          ],
        ),
        if (!barShown)
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: Gaps.lg),
            child: SizedBox(
              height: context.byFormat(phone: 0, tablet: 228, desktop: 170),
              child: curve,
            ),
          ),
      ],
    );
  }
}

/// The best score of each way of playing a piece, in its panel. A phone has room
/// for the rows only, and so has the foot of a page.
///
/// Drawings: `Refonte-catalogue-scores-*`, `Refonte-catalogue-une-main-*`,
/// `Refonte-batterie-catalogue-partiel-*`.
class PanelWays extends StatelessWidget {
  const PanelWays({
    super.key,
    required this.title,
    required this.tries,
    required this.ways,
    required this.steps,
    this.text,
    this.curve,
    this.brief = false,
  });

  /// The rows alone, where there is no room for more.
  final bool brief;
  final String title;

  /// How many, null when unknown.
  final String? tries;
  final List<WayScore> ways;
  final List<int> steps;

  /// What frees the place, until it is done.
  final String? text;
  final Widget? curve;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final rows = WayScores(ways: ways, steps: steps);
    if (brief) {
      return Padding(
        padding: EdgeInsets.only(top: ways.length < 3 ? 5 : 0),
        child: rows,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScoresTitle(title: title, tries: tries),
        const SizedBox(height: Gaps.sm),
        rows,
        if (text case final text?)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(text, style: type.muted(TextSize.s14)),
          ),
        if (curve case final curve?)
          Padding(
            padding: EdgeInsets.only(
              top: text == null ? 12 : 10,
              bottom: Gaps.lg,
            ),
            child: SizedBox(
              // What the rows and the sentence leave.
              height:
                  context.byFormat<double>(
                    phone: 0,
                    tablet: 166,
                    desktop: 134,
                  ) +
                  36 * (3 - ways.length) -
                  (text == null ? 0 : 24),
              child: curve,
            ),
          ),
      ],
    );
  }
}

/// The best score of a piece, at the end of its card.
///
/// Drawings: `Refonte-catalogue-scores-*`, `Refonte-catalogue-une-main-*`,
/// `Refonte-batterie-catalogue-partiel-*`.
class ScoreMark extends StatelessWidget {
  const ScoreMark({
    super.key,
    required this.score,
    required this.semanticLabel,
    this.mastered = false,
    this.mark,
    this.part,
  });

  final String score;

  /// The hands it was made with, a [WayMark].
  final Widget? mark;

  /// Says in words that it is not the score of the whole.
  final String? part;

  /// Says that it is a score, and that the piece is mastered.
  final String semanticLabel;
  final bool mastered;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Semantics(
      label: semanticLabel,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: Gaps.xs,
        children: [
          if (mastered)
            Icon(Icons.check_circle, size: 16, color: tokens.success),
          ?mark,
          if (part case final part?)
            Text(
              part,
              style: context.type.muted(
                context.metrics.compact ? TextSize.s13 : TextSize.s15,
                weight: FontWeight.w600,
              ),
            ),
          Text(
            score,
            style: context.type.text(
              context.metrics.compact ? TextSize.s13 : TextSize.s15,
              weight: FontWeight.w700,
              color: mastered ? tokens.success : null,
            ),
          ),
        ],
      ),
    );
  }
}

/// The state of a piece, at the end of its card.
///
/// Drawings: `Refonte-catalogue-mes-*`, `Refonte-favoris-*`,
/// `Refonte-collection-*`.
class PieceMark extends StatelessWidget {
  const PieceMark({
    super.key,
    required this.icon,
    required this.label,
    this.tone = PieceMarkTone.quiet,
  });

  final IconData icon;
  final String label;
  final PieceMarkTone tone;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final color = switch (tone) {
      PieceMarkTone.quiet => tokens.mutedText,
      PieceMarkTone.accent => tokens.accent,
      PieceMarkTone.error => tokens.error,
    };
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: context.metrics.compact ? 112 : 124,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: Gaps.xs,
        children: [
          Icon(icon, size: 16, color: color),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.text(
                context.metrics.compact ? TextSize.s12 : TextSize.s13,
                weight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum PieceMarkTone { quiet, accent, error }
