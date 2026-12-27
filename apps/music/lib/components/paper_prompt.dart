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
import 'cards.dart';

/// A sheet of paper that asks for a file: an empty staff, a badge, one title,
/// one action, and a [tip] at the bottom.
///
/// Drawings: `Refonte-import-*`, `Refonte-import-refus-*`.
class PaperPrompt extends StatelessWidget {
  const PaperPrompt({
    super.key,
    required this.icon,
    required this.title,
    required this.text,
    required this.actionLabel,
    required this.onAction,
    this.subject,
    this.tip,
    this.refused = false,
    this.dropArea = false,
    this.busyLabel,
  });

  final IconData icon;
  final String title;

  /// Named in bold before [text], such as the file that was refused.
  final String? subject;
  final String text;
  final String actionLabel;
  final VoidCallback? onAction;
  final String? tip;

  /// The badge takes the colour of an error.
  final bool refused;

  /// Dashes around the paper: a file can be dropped on it.
  final bool dropArea;

  /// While the file is being read, for a screen reader; the badge turns.
  final String? busyLabel;

  @override
  Widget build(BuildContext context) => PaperSurface(
    child: LayoutBuilder(
      builder: (context, constraints) {
        final tokens = context.tokens;
        final compact = context.metrics.compact;
        final badge = compact ? 52.0 : 88.0;
        final muted = context.type.muted(
          compact ? TextSize.s14 : TextSize.s18,
          weight: FontWeight.w500,
        );
        final above = constraints.maxHeight * (compact ? .44 : .4) - badge;
        return CustomPaint(
          painter: _EmptyStaffPainter(
            line: CymbraTokens.staffLine,
            dashes: dropArea ? CymbraTokens.staffBar : null,
            top: compact ? 24 : 64,
            side: compact ? 20 : 48,
            space: compact ? 9 : 16,
          ),
          child: CustomScrollView(
            // Leaves the drag to the page when it has nothing to scroll.
            primary: false,
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: compact ? 20 : 48),
                  child: Column(
                    children: [
                      SizedBox(height: math.max(0, above)),
                      CircleAvatar(
                        radius: badge / 2,
                        backgroundColor: refused ? tokens.error : tokens.accent,
                        child: busyLabel == null
                            ? Icon(
                                icon,
                                size: compact ? 28 : 46,
                                color: tokens.onAccent,
                              )
                            : CircularProgressIndicator(
                                color: tokens.onAccent,
                                semanticsLabel: busyLabel,
                              ),
                      ),
                      SizedBox(height: compact ? 5 : 14),
                      Semantics(
                        liveRegion: refused,
                        child: Text(
                          title,
                          textAlign: TextAlign.center,
                          style: context.type.title(
                            compact ? TitleSize.s24 : TitleSize.s46,
                          ),
                        ),
                      ),
                      SizedBox(height: compact ? 1 : 3),
                      Text.rich(
                        TextSpan(
                          children: [
                            if (subject case final subject?)
                              TextSpan(
                                text: '$subject ',
                                style: context.type.text(
                                  compact ? TextSize.s14 : TextSize.s18,
                                  weight: FontWeight.w700,
                                  color: tokens.mutedText,
                                ),
                              ),
                            TextSpan(text: text),
                          ],
                        ),
                        textAlign: TextAlign.center,
                        style: muted,
                      ),
                      SizedBox(height: compact ? 12 : 24),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          minWidth: compact ? 210 : 270,
                          minHeight: compact ? 48 : 60,
                        ),
                        child: FilledButton.icon(
                          onPressed: onAction,
                          icon: const Icon(Icons.folder_outlined),
                          label: Text(actionLabel),
                        ),
                      ),
                      const Spacer(),
                      const SizedBox(height: Gaps.md),
                      if (tip case final tip?)
                        Text(
                          tip,
                          textAlign: TextAlign.center,
                          style: context.type.muted(
                            compact ? TextSize.s13 : TextSize.s17,
                            weight: FontWeight.w500,
                          ),
                        ),
                      SizedBox(height: compact ? 18 : 44),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

/// Five empty lines across the top, and dashes around when files can be dropped.
class _EmptyStaffPainter extends CustomPainter {
  const _EmptyStaffPainter({
    required this.line,
    required this.dashes,
    required this.top,
    required this.side,
    required this.space,
  });

  final Color line;
  final Color? dashes;
  final double top;
  final double side;
  final double space;

  @override
  void paint(Canvas canvas, Size size) {
    final staff = Paint()
      ..color = line
      ..strokeWidth = 1.2;
    for (var i = 0; i < 5; i++) {
      final y = top + i * space;
      canvas.drawLine(Offset(side, y), Offset(size.width - side, y), staff);
    }
    if (dashes case final dashes?) {
      final edge = Path()
        ..addRRect(
          RRect.fromRectAndRadius(
            (Offset.zero & size).deflate(14),
            const Radius.circular(22),
          ),
        );
      final paint = Paint()
        ..color = dashes
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      for (final metric in edge.computeMetrics()) {
        for (var at = 0.0; at < metric.length; at += 19) {
          canvas.drawPath(metric.extractPath(at, at + 10), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_EmptyStaffPainter old) =>
      old.line != line ||
      old.dashes != dashes ||
      old.top != top ||
      old.side != side ||
      old.space != space;
}
