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

import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'opening_staff.dart';
import 'piece_title.dart';

/// Difficulty as one, two or three bars. The words next to it say it too.
///
/// Drawings: `Refonte-catalogue-*`.
class LevelBars extends StatelessWidget {
  const LevelBars({super.key, required this.level});

  /// From 1 to 3.
  final int level;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 3,
        children: [
          for (var i = 0; i < 3; i++)
            Container(
              width: 5,
              height: 8.0 + 4 * i,
              decoration: BoxDecoration(
                color: i < level ? tokens.accent : tokens.line,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
        ],
      ),
    );
  }
}

/// A piece in a list: its first notes, its title, its composer and its level. A
/// tile on a tablet and a computer, a row on a phone.
///
/// Drawings: `Refonte-catalogue-*`, `Refonte-batterie-catalogue-*`,
/// `Refonte-catalogue-mes-*`.
class PieceCard extends StatelessWidget {
  const PieceCard({
    super.key,
    required this.openingNotes,
    required this.drums,
    required this.title,
    required this.subtitle,
    required this.level,
    required this.levelLabel,
    required this.onPressed,
    this.timeSignature,
    this.selected = false,
    this.barsOnly = false,
    this.trailing,
    this.corner,
  });

  final String? openingNotes;
  final bool drums;
  final String? timeSignature;
  final String title;
  final String subtitle;

  /// From 1 to 3.
  final int level;

  /// The level in words, with the tempo where there is room for it.
  final String levelLabel;

  /// Whether [levelLabel] is only read aloud: [trailing] needs its room.
  final bool barsOnly;
  final VoidCallback onPressed;
  final bool selected;

  /// At the end of the level line: a score, or the state of an added piece.
  final Widget? trailing;

  /// A [DiscButton] over the corner of the paper. A row has no room for it.
  final Widget? corner;

  /// Space around a tile, where its selection frame is drawn. A grid leaves that
  /// much less between two tiles.
  static const double frame = 8;

  /// Height of a card, for the grid or the list that holds it. It grows with the
  /// text size of the device; [paper] is the height of the staff of a tile.
  static double heightOf(BuildContext context, {double paper = 146}) =>
      context.metrics.compact
      // The words of a long title go beside the frame of the paper.
      ? math.max(
          2 * frame + math.max(_rowPaper, _scaled(context, 62)),
          2 * _border + _scaled(context, 74),
        )
      : 2 * frame + paper + _wordsHeight(context);

  static const double _rowPaper = 68;
  static const double _border = 2;

  /// Under the paper of a tile.
  static double _wordsHeight(BuildContext context) => 16 + _scaled(context, 84);

  static double _scaled(BuildContext context, double height) =>
      MediaQuery.textScalerOf(context).scale(height / 10) * 10;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final tokens = context.tokens;
    final radius = BorderRadius.circular(compact ? CymbraMetrics.entry : 24);
    final card = Material(
      color: selected
          ? tokens.raised
          : (compact ? tokens.surface : Colors.transparent),
      borderRadius: radius,
      child: InkWell(
        onTap: onPressed,
        borderRadius: radius,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(
              color: selected ? tokens.accent : Colors.transparent,
              width: _border,
            ),
          ),
          child: Padding(
            padding: compact
                ? const EdgeInsets.symmetric(horizontal: frame - _border)
                : const EdgeInsets.all(frame - _border),
            child: compact ? _row(context) : _tile(context),
          ),
        ),
      ),
    );
    return Stack(
      fit: StackFit.passthrough,
      children: [
        MergeSemantics(
          child: Semantics(button: true, selected: selected, child: card),
        ),
        if (corner case final corner? when !compact)
          Positioned.fill(
            bottom: frame + _wordsHeight(context) - 14,
            right: frame - 2,
            child: Align(alignment: Alignment.bottomRight, child: corner),
          ),
      ],
    );
  }

  Widget _tile(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(child: _staff(space: 8.2, radius: 18)),
      SizedBox(
        height: _wordsHeight(context),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 11, 4, 0),
          child: _words(
            context,
            title.length > 22 ? TitleSize.s16 : TitleSize.s18,
            TitleSize.s16,
            TextSize.s14,
            TextSize.s13,
          ),
        ),
      ),
    ],
  );

  Widget _row(BuildContext context) => Row(
    spacing: Gaps.md,
    children: [
      SizedBox(width: 146, height: 68, child: _staff(space: 4.7, radius: 10)),
      Expanded(
        child: _words(
          context,
          TitleSize.s15,
          TitleSize.s15,
          TextSize.s13,
          TextSize.s12,
        ),
      ),
    ],
  );

  Widget _staff({required double space, required double radius}) =>
      OpeningStaff(
        openingNotes: openingNotes,
        drums: drums,
        timeSignature: timeSignature,
        space: space,
        radius: radius,
      );

  Widget _words(
    BuildContext context,
    TitleSize titleSize,
    TitleSize longSize,
    TextSize subtitleSize,
    TextSize levelSize,
  ) => LayoutBuilder(
    builder: (context, box) {
      final tight =
          context.metrics.compact &&
          PieceTitle.isLong(context, title, titleSize, box.maxWidth);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: context.metrics.compact
            ? MainAxisAlignment.center
            : MainAxisAlignment.start,
        children: [
          PieceTitle(title, size: titleSize, longSize: longSize),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.type.muted(subtitleSize, height: tight ? 1.25 : 1.4),
          ),
          SizedBox(height: tight ? 1 : Gaps.xs),
          Row(
            spacing: Gaps.sm,
            children: [
              LevelBars(level: level),
              Expanded(
                child: Text(
                  barsOnly ? '' : levelLabel,
                  semanticsLabel: levelLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.muted(levelSize),
                ),
              ),
              ?trailing,
            ],
          ),
        ],
      );
    },
  );
}

/// A round button that listens to a piece or plays it, cut out of what is behind.
///
/// Drawings: `Refonte-catalogue-*`, `Refonte-accueil-provisoire-*`.
class DiscButton extends StatelessWidget {
  const DiscButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.behind,
    this.size = CymbraMetrics.touch,
  });

  final IconData icon;

  /// Read aloud, and shown when the pointer rests on it.
  final String label;
  final VoidCallback? onPressed;

  /// Colour of the ring around it, the page when not given.
  final Color? behind;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: ShapeDecoration(
        color: behind ?? tokens.background,
        shape: const CircleBorder(),
      ),
      child: IconButton.filled(
        onPressed: onPressed,
        tooltip: label,
        style: IconButton.styleFrom(
          fixedSize: Size.square(size),
          minimumSize: Size.square(size),
          padding: EdgeInsets.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          backgroundColor: tokens.accent,
          foregroundColor: tokens.onAccent,
          disabledBackgroundColor: tokens.raised,
          disabledForegroundColor: tokens.mutedText,
        ),
        iconSize: 26,
        icon: Icon(icon),
      ),
    );
  }
}
