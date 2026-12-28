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

/// A badge in the grid: its seal, its name and where the player stands.
///
/// Drawings: `Refonte-badges-*`.
class BadgeTile extends StatelessWidget {
  const BadgeTile({
    super.key,
    required this.seal,
    required this.name,
    required this.status,
    required this.earned,
    required this.selected,
    required this.onPressed,
    this.tag,
  });

  final Widget seal;
  final String name;
  final String status;
  final bool earned;
  final bool selected;
  final VoidCallback onPressed;

  /// A word on the corner of the seal, such as "new".
  final String? tag;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final compact = context.metrics.compact;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(compact ? 14 : 20),
      side: selected
          ? BorderSide(color: tokens.accent, width: 3)
          : BorderSide.none,
    );
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? tokens.surface : Colors.transparent,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onPressed,
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: compact ? 6 : 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    seal,
                    if (tag case final tag?)
                      Positioned(
                        left: compact ? 18 : 42,
                        top: compact ? -5 : -4,
                        child: _Tag(tag),
                      ),
                  ],
                ),
                SizedBox(height: compact ? 3 : 6),
                // A long name shrinks a little rather than lose its end.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    name,
                    maxLines: 1,
                    style: context.type.text(
                      compact ? TextSize.s13 : TextSize.s16,
                      weight: FontWeight.w600,
                      height: 1.35,
                    ),
                  ),
                ),
                Text(
                  status,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  style: context.type.text(
                    compact ? TextSize.s12 : TextSize.s14,
                    weight: earned ? FontWeight.w600 : FontWeight.w400,
                    color: earned ? tokens.success : tokens.mutedText,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ShapeDecoration(
      color: context.tokens.accent,
      shape: const StadiumBorder(),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      child: Text(
        label,
        style: context.type.text(
          TextSize.s12,
          weight: FontWeight.w700,
          color: context.tokens.onAccent,
          height: 1.3,
        ),
      ),
    ),
  );
}
