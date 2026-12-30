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
import '../theme/cymbra_type.dart';
import 'buttons.dart';
import 'opening_staff.dart';

/// The window that changes one of the pieces in progress: a title, a sentence
/// with a piece in bold, the pieces to choose from, and the way out.
///
/// Drawings: `Refonte-echange-*`, `Refonte-partiel-echange-*`,
/// `Refonte-batterie-echange-*`.
class SwapWindow extends StatelessWidget {
  const SwapWindow({
    super.key,
    required this.title,
    required this.text,
    required this.piece,
    required this.rows,
    required this.foot,
  });

  final String title;

  /// The sentence under the title, given the name of the piece.
  final String Function(String title) text;

  /// The name in bold in [text].
  final String piece;
  final List<Widget> rows;
  final Widget foot;

  /// Stands for the piece in the sentence, to find where it goes.
  static const _mark = '\u0001';

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final margin = compact ? 20.0 : 32.0;
    final around = text(_mark).split(_mark);
    return Dialog(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: compact ? 640 : 660),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            margin,
            compact ? 12 : 24,
            margin,
            compact ? 14 : 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          title,
                          style: context.type.title(
                            compact ? TitleSize.s21 : TitleSize.s32,
                          ),
                        ),
                      ),
                      SizedBox(height: compact ? 2 : 10),
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(text: around.first),
                            TextSpan(text: piece, style: emphasis()),
                            TextSpan(text: around.last),
                          ],
                        ),
                        style: context.type.muted(
                          compact ? TextSize.s14 : TextSize.s17,
                        ),
                      ),
                      SizedBox(height: compact ? 10 : 28),
                      ...rows,
                    ],
                  ),
                ),
              ),
              SizedBox(height: compact ? 0 : 6),
              foot,
            ],
          ),
        ),
      ),
    );
  }
}

/// A piece of a [SwapWindow]: its first notes, its name, how far it is, and the
/// button that picks it.
class SwapRow extends StatelessWidget {
  const SwapRow({
    super.key,
    required this.openingNotes,
    required this.drums,
    this.timeSignature,
    required this.title,
    required this.state,
    this.note,
    required this.action,
    this.actionIcon,
    required this.actionLabel,
    required this.onPressed,
  });

  final String? openingNotes;
  final bool drums;
  final String? timeSignature;
  final String title;

  /// Its score, or its level; nothing when [note] says it all.
  final Widget? state;

  /// Why it still holds its place, with the colour of what was played.
  final ({String text, Color color})? note;
  final String action;
  final IconData? actionIcon;

  /// Read aloud for the button: it names the pieces.
  final String actionLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final compact = context.metrics.compact;
    final icon = actionIcon;
    return Padding(
      padding: EdgeInsets.only(bottom: compact ? 12 : 18),
      child: Row(
        children: [
          SizedBox(
            width: compact ? 112 : 148,
            height: compact ? 62 : 86,
            child: OpeningStaff(
              openingNotes: openingNotes,
              drums: drums,
              timeSignature: timeSignature,
              space: compact ? 4.6 : 6,
              atMost: compact ? 3 : 4,
              radius: compact ? 10 : 14,
            ),
          ),
          SizedBox(width: compact ? 14 : 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: compact ? 2 : 6,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.title(
                    compact ? TitleSize.s16 : TitleSize.s20,
                    weight: FontWeight.w700,
                  ),
                ),
                ?state,
                if (note case (:final text, :final color))
                  Row(
                    spacing: 6,
                    children: [
                      SizedBox.square(
                        dimension: 9,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: color,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                      Flexible(
                        child: Text(
                          text,
                          style: context.type.text(
                            compact ? TextSize.s12 : TextSize.s14,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          SizedBox(width: compact ? 20 : 28),
          ConstrainedBox(
            constraints: BoxConstraints(minWidth: compact ? 120 : 138),
            child: ButtonScale(
              size: ButtonSize.small,
              side: Gaps.md,
              child: ElevatedButton.icon(
                onPressed: onPressed,
                icon: icon == null ? null : Icon(icon),
                label: Text(action, semanticsLabel: actionLabel),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
