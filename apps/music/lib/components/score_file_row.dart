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

import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';

/// A score named by a file: a piece of paper, its title, a line below, and what
/// can be done with it or became of it.
///
/// Drawings: `Refonte-import-plusieurs-*`, `Refonte-import-resultat-*`.
class ScoreFileRow extends StatelessWidget {
  const ScoreFileRow({
    super.key,
    required this.title,
    required this.text,
    this.trailing,
  });

  final String title;
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final inset = compact ? 8.0 : 12.0;
    return Material(
      color: tokens.surface,
      borderRadius: BorderRadius.circular(compact ? 14 : 20),
      child: Padding(
        padding: EdgeInsets.all(inset),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: compact ? 56 : 92,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: tokens.paper,
                borderRadius: BorderRadius.circular(compact ? 8 : 12),
              ),
              child: Icon(
                Icons.music_note,
                size: compact ? 24 : 34,
                color: tokens.onPaper.accent,
              ),
            ),
            SizedBox(width: compact ? 14 : 20),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: compact ? 2 : 4,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.title(
                      compact ? TitleSize.s16 : TitleSize.s21,
                      weight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.muted(
                      compact ? TextSize.s12 : TextSize.s15,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: Gaps.sm),
            if (trailing case final trailing?) Center(child: trailing),
          ],
        ),
      ),
    );
  }
}

/// Rows of the same height, five of them filling the page as drawn; more
/// scroll.
class ScoreFileList extends StatelessWidget {
  const ScoreFileList({super.key, required this.rows});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final gap = compact ? 6.0 : 12.0;
    // Room for the title and the line below, at the player's text size.
    final least = MediaQuery.textScalerOf(context).scale(compact ? 56 : 80);
    return LayoutBuilder(
      builder: (context, constraints) => ListView.separated(
        padding: EdgeInsets.zero,
        itemCount: rows.length,
        separatorBuilder: (_, _) => SizedBox(height: gap),
        itemBuilder: (_, i) => SizedBox(
          height: ((constraints.maxHeight - (compact ? 8 : 0)) / 5 - gap).clamp(
            least,
            double.infinity,
          ),
          child: rows[i],
        ),
      ),
    );
  }
}

/// What became of one file, in a word and a sign.
class RowOutcome extends StatelessWidget {
  const RowOutcome({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
  });

  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    return Padding(
      padding: EdgeInsets.only(right: compact ? 6 : 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: Gaps.sm,
        children: [
          Icon(icon, size: compact ? 20 : 24, color: color),
          Text(
            label,
            style: context.type.text(
              compact ? TextSize.s14 : TextSize.s17,
              weight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
