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

import '../notation/open_groove.dart';
import '../painters/instrument_drawings.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';
import 'cards.dart';
import 'opening_staff.dart';

/// The drum kit of the drawings on a sheet of colour [paper], a decoration.
class DrumKitDrawing extends StatelessWidget {
  const DrumKitDrawing({super.key, required this.paper, this.tom = false});

  final Color paper;
  final bool tom;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: paper,
    child: CustomPaint(
      size: Size.infinite,
      painter: DrumKitDrawingPainter(
        tom: tom,
        colors: (
          paper: paper,
          shell: const Color(0xFF7A2333),
          rim: const Color(0xFFCFC7B8),
          head: const Color(0xFFFBF6EA),
          cymbal: const Color(0xFFD8B45E),
          cymbalEdge: const Color(0xFF8A6F35),
          cymbalBell: const Color(0xFFA8842F),
          stand: const Color(0xFF8D8595),
        ),
      ),
    ),
  );
}

/// The piano or the drums, to choose between: a few notes and the instrument.
///
/// Drawings: `Refonte-premier-lancement-*`.
class InstrumentCard extends StatelessWidget {
  const InstrumentCard({
    super.key,
    required this.label,
    required this.openingNotes,
    required this.drums,
    required this.onPressed,
  });

  final String label;

  /// Drawn on the piano card; the drum card always shows an open groove.
  final String? openingNotes;
  final bool drums;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => _PaperButton(
    radius: context.metrics.compact ? 20 : 32,
    onPressed: onPressed,
    child: LayoutBuilder(builder: _content),
  );

  Widget _content(BuildContext context, BoxConstraints constraints) {
    final compact = context.metrics.compact;
    final height = constraints.maxHeight;
    final width = constraints.maxWidth;
    final header = compact ? 62.0 : 112.0;
    final side = compact ? 20.0 : 36.0;
    final keys = height * (compact ? .42 : .4);
    return Stack(
      children: [
        if (drums) ...[
          Positioned(
            top: header,
            left: 0,
            right: 0,
            bottom: compact ? height * .427 : keys,
            child: OpeningStaff(
              openingNotes: openGrooveBars,
              drums: true,
              space: compact ? 8.15 : 18.5,
              radius: 0,
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: compact ? height * .39 : keys + 26,
            child: Center(
              child: SizedBox(
                width: width * (compact ? .765 : .79),
                child: DrumKitDrawing(paper: context.tokens.paper),
              ),
            ),
          ),
        ] else ...[
          Positioned(
            top: compact ? 26 : 66,
            left: 0,
            right: 0,
            height: height - keys - (compact ? 0 : 20),
            child: OpeningStaff(
              openingNotes: openingNotes,
              drums: false,
              space: compact ? 8 : 16,
              radius: 0,
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: keys,
            child: const CustomPaint(
              painter: KeysPainter(
                colors: (
                  bed: Color(0xFF1A151F),
                  white: Color(0xFFFBF7EC),
                  black: Color(0xFF1B1621),
                ),
              ),
            ),
          ),
        ],
        Positioned(
          top: compact ? 12 : 30,
          left: side,
          right: compact ? 16 : side,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.title(
                    compact ? TitleSize.s28 : TitleSize.s52,
                  ),
                ),
              ),
              _Disc(icon: Icons.chevron_right, size: compact ? 48 : 64),
            ],
          ),
        ),
      ],
    );
  }
}

/// One of the first pieces to play: its first notes, its title, its level and
/// its length.
///
/// Drawings: `Refonte-premier-morceau-*`, `Refonte-premier-morceau-batterie-*`.
class FirstPieceCard extends StatelessWidget {
  const FirstPieceCard({
    super.key,
    required this.openingNotes,
    required this.drums,
    required this.title,
    required this.level,
    required this.length,
    required this.onPressed,
  });

  final String? openingNotes;
  final bool drums;
  final String title;
  final String level;

  /// How many bars, and what is in them.
  final String length;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => _PaperButton(
    radius: context.metrics.compact ? 18 : 30,
    onPressed: onPressed,
    child: Builder(builder: _content),
  );

  Widget _content(BuildContext context) {
    final compact = context.metrics.compact;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: compact ? 6 : 16),
        Expanded(
          child: OpeningStaff(
            openingNotes: openingNotes,
            drums: drums,
            space: compact ? 7.6 : 12.5,
            radius: 0,
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            compact ? 16 : 28,
            compact ? 6 : 10,
            compact ? 8 : 22,
            0,
          ),
          child: Container(
            constraints: BoxConstraints(minHeight: compact ? 48 : 84),
            alignment: Alignment.centerLeft,
            child: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.type.title(
                compact ? TitleSize.s20 : TitleSize.s32,
                height: compact ? 23 / 20 : 36 / 32,
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            compact ? 16 : 28,
            compact ? 0 : 6,
            compact ? 12 : 24,
            compact ? 12 : 28,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      level,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.text(
                        compact ? TextSize.s14 : TextSize.s18,
                        weight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: compact ? 2 : 4),
                    Text(
                      length,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.muted(
                        compact ? TextSize.s12 : TextSize.s16,
                        weight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              _Disc(icon: Icons.play_arrow, size: compact ? 48 : 72),
            ],
          ),
        ),
      ],
    );
  }
}

/// A sheet of ivory paper that is one button.
class _PaperButton extends StatelessWidget {
  const _PaperButton({
    required this.radius,
    required this.onPressed,
    required this.child,
  });

  final double radius;
  final VoidCallback onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      button: true,
      child: PaperSurface(
        radius: radius,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // A drawing of fixed size: its words cannot grow without end.
            MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.3,
              child: child,
            ),
            // Above the drawings, or its ripple would stay hidden under them.
            Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: onPressed,
                borderRadius: BorderRadius.circular(radius),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The mark that a card leads somewhere. The card itself is the button.
class _Disc extends StatelessWidget {
  const _Disc({required this.icon, required this.size});

  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: tokens.accent,
          shape: const CircleBorder(),
        ),
        child: Icon(icon, size: size * .6, color: tokens.onAccent),
      ),
    );
  }
}
