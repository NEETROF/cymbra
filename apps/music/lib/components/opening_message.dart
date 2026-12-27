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

import '../theme/app_theme.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'buttons.dart';
import 'score_bar.dart';

/// Something to do about a piece that waits for its first note.
class OpeningAction {
  const OpeningAction({
    this.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.main = false,
  });

  final Key? key;
  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  /// The one that starts the piece.
  final bool main;

  /// Its button; with [bare], only the icon at that size, where the words do not
  /// fit.
  Widget button({Size? bare}) {
    if (bare != null) {
      return Tooltip(
        message: label,
        child: (main ? FilledButton.new : ElevatedButton.new)(
          key: key,
          onPressed: onPressed,
          style: ButtonStyle(
            padding: const WidgetStatePropertyAll(EdgeInsets.zero),
            fixedSize: WidgetStatePropertyAll(bare),
          ),
          child: Icon(icon),
        ),
      );
    }
    return (main ? FilledButton.icon : ElevatedButton.icon)(
      key: key,
      onPressed: onPressed,
      icon: Icon(icon),
      label: Text(label),
    );
  }
}

/// What to do now that a piece is ready, written over it, with a few actions.
///
/// Drawings: `Refonte-ouverture-*`, `Refonte-ouverture-sans-clavier-*`, and
/// `Refonte-batterie-ouverture-*` for the one on a card.
class OpeningMessage extends StatelessWidget {
  const OpeningMessage({
    super.key,
    required this.title,
    required this.text,
    this.best,
    required this.actions,
    this.onCard = false,
  });

  /// Two lines at most, already cut.
  final String title;
  final String text;

  /// The best score so far: its name, its value in words, and from 0 to 1.
  final ({String label, String value, double fraction})? best;
  final List<OpeningAction> actions;

  /// On its own card, where what is behind would make it hard to read.
  final bool onCard;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: context.type
                .title(compact ? TitleSize.s21 : TitleSize.s40)
                .copyWith(height: compact ? 1.2 : 1.15),
          ),
        ),
        SizedBox(height: compact ? 5 : 10),
        Text(
          text,
          style: context.type.muted(compact ? TextSize.s13 : TextSize.s17),
        ),
        if (best case final best?) ...[
          SizedBox(height: compact ? 8 : 20),
          ExcludeSemantics(
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    best.label,
                    style: context.type.muted(
                      compact ? TextSize.s13 : TextSize.s15,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  best.value,
                  style: context.type.text(
                    compact ? TextSize.s14 : TextSize.s17,
                    weight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: compact ? 4 : 8),
          ScoreBar(
            value: best.fraction,
            semanticLabel: '${best.label} : ${best.value}',
            steps: const [.6, .9],
          ),
        ],
        SizedBox(height: compact ? 12 : 22),
        ButtonScale(
          size: compact ? ButtonSize.small : ButtonSize.medium,
          child: Wrap(
            spacing: compact ? 10 : 12,
            runSpacing: Gaps.sm,
            children: [for (final action in actions) action.button()],
          ),
        ),
      ],
    );
    final width = compact ? (onCard ? 372.0 : 338.0) : 560.0;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: width),
      child: onCard
          ? Material(
              color: tokens.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(compact ? 18 : 26),
                side: BorderSide(color: tokens.line),
              ),
              child: Padding(
                padding: EdgeInsets.all(compact ? 16 : 28),
                child: body,
              ),
            )
          : body,
    );
  }
}
