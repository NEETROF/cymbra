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

/// The beats counted down before a rhythm, in a row, the current one lit.
///
/// It fills the place of the answers but does not look like one: there is
/// nothing to touch yet. A finger landing is still told to [onTouched], for a
/// first note played a little ahead.
///
/// Drawings: `Refonte-lecon-rythme-decompte-*`, `Refonte-test-rythme-decompte-*`.
class CountIn extends StatelessWidget {
  const CountIn({
    super.key,
    required this.beats,
    required this.left,
    this.onTouched,
  });

  /// Beats counted in all.
  final int beats;

  /// The number being counted, from [beats] down to 1.
  final int left;
  final VoidCallback? onTouched;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    return Semantics(
      container: true,
      liveRegion: true,
      label: '$left',
      excludeSemantics: true,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) => onTouched?.call(),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(compact ? 18 : 28),
            border: Border.all(color: tokens.line, width: compact ? 1.5 : 2),
          ),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: compact ? 22 : 44,
                children: [
                  for (var beat = beats; beat > 0; beat--)
                    _Beat(beat, left: left),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Beat extends StatelessWidget {
  const _Beat(this.beat, {required this.left});

  final int beat;
  final int left;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final lit = beat == left;
    return Container(
      width: compact ? 76 : 132,
      height: compact ? 76 : 132,
      alignment: Alignment.center,
      decoration: lit
          ? BoxDecoration(shape: BoxShape.circle, color: tokens.accentSoft)
          : null,
      child: Text(
        '$beat',
        style: context.type.title(
          lit
              ? (compact ? TitleSize.s44 : TitleSize.s76)
              : (compact ? TitleSize.s28 : TitleSize.s46),
          weight: FontWeight.w800,
          color: lit
              ? tokens.accent
              : tokens.mutedText.withValues(alpha: beat > left ? .44 : 1),
        ),
      ),
    );
  }
}
