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

import '../painters/input_picture.dart';
import '../theme/cymbra_metrics.dart';
import '../theme/cymbra_tokens.dart';
import '../theme/cymbra_type.dart';

/// One of the two ways a piano reaches the app, with its picture.
///
/// Drawings: `Refonte-micro-choix-*`.
class InputCard extends StatelessWidget {
  const InputCard({
    super.key,
    required this.microphone,
    required this.title,
    required this.kind,
    required this.text,
    required this.status,
    required this.selected,
    required this.onTap,
  });

  final bool microphone;
  final String title;

  /// Which pianos it suits.
  final String kind;
  final String text;
  final String status;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(compact ? 20 : 32),
      side: BorderSide(
        color: selected ? tokens.accent : tokens.line,
        width: selected ? 3 : 1,
      ),
    );
    final picture = CustomPaint(
      painter: InputPicture(
        microphone: microphone,
        compact: compact,
        outline: tokens.mutedText,
        waves: tokens.accent,
      ),
    );
    final icon = SizedBox.square(
      dimension: compact ? 48 : 64,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: selected ? tokens.accent : tokens.raised,
          shape: const CircleBorder(),
        ),
        child: Icon(
          microphone ? Icons.mic_rounded : Icons.cable,
          size: compact ? 26 : 34,
          color: selected ? tokens.onAccent : tokens.text,
        ),
      ),
    );
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          spacing: compact ? 12 : 18,
          children: [
            icon,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.title(
                      compact ? TitleSize.s22 : TitleSize.s32,
                    ),
                  ),
                  Text(
                    kind,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.muted(
                      compact ? TextSize.s14 : TextSize.s18,
                      weight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: compact ? 16 : 20),
        Text(
          text,
          style: context.type.text(
            compact ? TextSize.s14 : TextSize.s18,
            height: 1.45,
          ),
        ),
        if (compact) const Spacer() else const SizedBox(height: 15),
        Text(
          status,
          style: context.type.text(
            compact ? TextSize.s13 : TextSize.s16,
            weight: FontWeight.w600,
            color: selected ? tokens.accent : tokens.mutedText,
          ),
        ),
      ],
    );
    return MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        checked: selected,
        child: Material(
          color: tokens.surface,
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: compact
                ? Stack(
                    children: [
                      Positioned(
                        right: 0,
                        bottom: 0,
                        width: InputPicture.smallSize.width,
                        height: InputPicture.smallSize.height,
                        child: picture,
                      ),
                      Padding(padding: const EdgeInsets.all(18), child: words),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: ColoredBox(color: tokens.raised, child: picture),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(32, 17, 32, 19),
                        child: words,
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// One of the microphones of the computer.
///
/// Drawings: `Refonte-micro-entree-*`.
class MicrophoneCard extends StatelessWidget {
  const MicrophoneCard({
    super.key,
    required this.icon,
    required this.title,
    required this.detail,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String detail;
  final bool selected;

  /// Null for one too slow to play with.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(24),
      side: BorderSide(
        color: selected ? tokens.accent : tokens.line,
        width: selected ? 3 : 1,
      ),
    );
    return MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        checked: selected,
        enabled: onTap != null,
        child: Opacity(
          opacity: onTap == null ? .55 : 1,
          child: Material(
            color: selected ? tokens.accentSoft : tokens.surface,
            shape: shape,
            child: InkWell(
              customBorder: shape,
              onTap: onTap,
              child: SizedBox(
                height: 108,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Row(
                    spacing: Gaps.xl,
                    children: [
                      SizedBox.square(
                        dimension: 60,
                        child: DecoratedBox(
                          decoration: ShapeDecoration(
                            color: selected ? tokens.accent : tokens.raised,
                            shape: const CircleBorder(),
                          ),
                          child: Icon(
                            icon,
                            size: 32,
                            color: selected ? tokens.onAccent : tokens.text,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.type.title(
                                TitleSize.s24,
                                weight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              detail,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.type.text(
                                TextSize.s17,
                                color: selected
                                    ? tokens.accent
                                    : tokens.mutedText,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (onTap != null)
                        Icon(
                          selected
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                          size: 28,
                          color: selected ? tokens.accent : tokens.mutedText,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
